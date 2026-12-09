// =============================================================================
// id_stage_tb.sv - testbench for id_stage (Sections 4.2.2, 4.4.2, 4.5.9, 12.6,
// 12.7; D-01, D-06; HR-04, HR-05; BR-04, BR-05; Tables 5.2, 5.5, 12.5)
// =============================================================================
`timescale 1ns/1ps
module id_stage_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;

  logic        clk = 1'b0;
  logic        rst_n;
  logic [31:0] instr, pc, pc_plus4, pred_target, wb_data, mem_fwd_data;
  logic        pred_taken, wb_reg_write, fwd_br_a, fwd_br_b, stall, exe_redirect;
  logic [4:0]  wb_rd;

  logic        reg_write, mem_write, mem_read, alu_src_b, jal, jalr, use_rs1, use_rs2, branch;
  logic [1:0]  wb_sel;
  logic [3:0]  alu_ctrl;
  logic [2:0]  funct3;
  logic [31:0] rs1_data, rs2_data, imm, o_pc, o_pc_plus4;
  logic [4:0]  rs1, rs2, rd;
  logic        id_redirect, bp_update, bp_taken;
  logic [31:0] id_redirect_pc, bp_pc, bp_target;

  always #5 clk = ~clk;

  id_stage dut_id_stage (
    .i_clk(clk), .i_rst_n(rst_n), .i_instr(instr), .i_pc(pc), .i_pc_plus4(pc_plus4),
    .i_pred_taken(pred_taken), .i_pred_target(pred_target),
    .i_wb_reg_write(wb_reg_write), .i_wb_rd(wb_rd), .i_wb_data(wb_data),
    .i_fwd_br_a(fwd_br_a), .i_fwd_br_b(fwd_br_b), .i_mem_fwd_data(mem_fwd_data),
    .i_stall(stall), .i_exe_redirect(exe_redirect),
    .o_reg_write(reg_write), .o_mem_write(mem_write), .o_mem_read(mem_read), .o_wb_sel(wb_sel),
    .o_alu_ctrl(alu_ctrl), .o_alu_src_b(alu_src_b), .o_jal(jal), .o_jalr(jalr), .o_funct3(funct3),
    .o_rs1_data(rs1_data), .o_rs2_data(rs2_data), .o_imm(imm), .o_rs1(rs1), .o_rs2(rs2),
    .o_use_rs1(use_rs1), .o_use_rs2(use_rs2), .o_rd(rd), .o_pc(o_pc), .o_pc_plus4(o_pc_plus4),
    .o_branch(branch), .o_id_redirect(id_redirect), .o_id_redirect_pc(id_redirect_pc),
    .o_bp_update(bp_update), .o_bp_pc(bp_pc), .o_bp_taken(bp_taken), .o_bp_target(bp_target)
  );

  task automatic wb_write(input int r, input logic [31:0] v);
    @(negedge clk); wb_reg_write = 1; wb_rd = 5'(r); wb_data = v;
    @(posedge clk); #1; wb_reg_write = 0;
  endtask

  task automatic set_instr(input logic [31:0] ins, input logic [31:0] p);
    instr = ins; pc = p; pc_plus4 = p + 4; #1;
  endtask

  // {id_redirect, id_redirect_pc, bp_update, bp_taken, bp_target, bp_pc}
  task automatic br(input string name, input logic exp_red, input logic [31:0] exp_red_pc,
                    input logic exp_upd, input logic exp_tk, input logic [31:0] exp_tgt);
    #1;
    error_count += check({name, ": id_redirect"},    id_redirect,    exp_red);
    error_count += check({name, ": id_redirect_pc"}, id_redirect_pc, exp_red_pc);
    error_count += check({name, ": bp_update"},      bp_update,      exp_upd);
    error_count += check({name, ": bp_taken"},       bp_taken,       exp_tk);
    error_count += check({name, ": bp_target"},      bp_target,      exp_tgt);
    error_count += check({name, ": bp_pc"},          bp_pc,          pc);
  endtask

  task automatic run_tests();
    instr = 32'h0000_0013; pc = 0; pc_plus4 = 4; pred_taken = 0; pred_target = 0;
    wb_reg_write = 0; wb_rd = 0; wb_data = 0; fwd_br_a = 0; fwd_br_b = 0; mem_fwd_data = 0;
    stall = 0; exe_redirect = 0;
    rst_n = 1; #1 rst_n = 0; #2; rst_n = 1;

    wb_write(1, 32'd5);  wb_write(2, 32'd5);  wb_write(3, 32'd7);
    wb_write(5, 32'hFFFF_FFFF); wb_write(6, 32'd1);

    // ---- R-type decode, fields and register read
    set_instr(rv_add(4, 1, 3), 32'h0000_0010);
    error_count += check("add: rs1/rs2/rd", {rs1, rs2, rd}, {5'd1, 5'd3, 5'd4});
    error_count += check("add: rs1_data", rs1_data, 32'd5);
    error_count += check("add: rs2_data", rs2_data, 32'd7);
    error_count += check("add: control {rw,mw,mr,wb,alu,srcb,jal,jalr}",
                         {reg_write, mem_write, mem_read, wb_sel, alu_ctrl, alu_src_b, jal, jalr},
                         {1'b1, 1'b0, 1'b0, 2'b00, 4'b0000, 1'b0, 1'b0, 1'b0});
    error_count += check("add: use_rs1/use_rs2/branch", {use_rs1, use_rs2, branch}, 3'b110);
    error_count += check("add: pc pass", o_pc, 32'h10);
    error_count += check("add: pc_plus4 pass", o_pc_plus4, 32'h14);
    error_count += check("add: funct3", funct3, 3'b000);
    // R-type: imm_sel driven 0 (I format) so imm = instr[31:20] = 3; br_target = pc + 3
    br("add (not a branch)", 0, 32'h14, 0, 0, 32'h13);

    // ---- register file bypass from WB (D-06, HR-05)
    wb_reg_write = 1; wb_rd = 5'd3; wb_data = 32'h0000_0099; #1;
    error_count += check("WB bypass on rs2", rs2_data, 32'h99);
    wb_reg_write = 0; #1;
    error_count += check("no bypass when WB is idle", rs2_data, 32'd7);

    // ---- x0 reads 0
    set_instr(rv_add(4, 0, 0), 32'h0);
    error_count += check("x0 reads 0", {rs1_data, rs2_data}, 64'h0);

    // ---- load decode
    set_instr(rv_lw(7, 1, -4), 32'h20);
    error_count += check("lw: mem_read/wb_sel/alu_src_b/imm", {mem_read, wb_sel, alu_src_b, imm},
                         {1'b1, 2'b01, 1'b1, 32'hFFFF_FFFC});
    error_count += check("lw: use_rs1/use_rs2", {use_rs1, use_rs2}, 2'b10);

    // ---- jalr decode
    set_instr(rv_jalr(1, 5, 8), 32'h24);
    error_count += check("jalr: jalr/jal/wb_sel", {jalr, jal, wb_sel}, {1'b1, 1'b0, 2'b10});

    // ---- branch resolution (Table 12.5)
    set_instr(rv_beq(1, 2, 16), 32'h40); pred_taken = 0; pred_target = 0;
    br("beq taken, predicted NT -> redirect to target", 1, 32'h50, 1, 1, 32'h50);
    error_count += check("beq: branch output", branch, 1'b1);

    pred_taken = 1; pred_target = 32'h50;
    br("beq taken, predicted T same target -> no redirect", 0, 32'h50, 1, 1, 32'h50);

    pred_target = 32'h60;
    br("beq taken, predicted T other target -> redirect", 1, 32'h50, 1, 1, 32'h50);

    set_instr(rv_bne(1, 2, 16), 32'h40); pred_taken = 1; pred_target = 32'h50;
    br("bne not taken, predicted T -> redirect to PC+4", 1, 32'h44, 1, 0, 32'h50);

    pred_taken = 0;
    br("bne not taken, predicted NT -> none", 0, 32'h44, 1, 0, 32'h50);

    // signed / unsigned compares, negative offset
    set_instr(rv_blt(5, 6, -8), 32'h80); pred_taken = 0;
    br("blt -1 < 1 taken (signed)", 1, 32'h78, 1, 1, 32'h78);
    set_instr(rv_bltu(5, 6, -8), 32'h80);
    br("bltu 0xFFFFFFFF < 1 not taken", 0, 32'h84, 1, 0, 32'h78);
    set_instr(rv_bge(6, 5, 12), 32'h80);
    br("bge 1 >= -1 taken", 1, 32'h8C, 1, 1, 32'h8C);
    set_instr(rv_bgeu(6, 5, 12), 32'h80);
    br("bgeu 1 >= 0xFFFFFFFF not taken", 0, 32'h84, 1, 0, 32'h8C);

    // stall blocks resolution and update (BR-05)
    set_instr(rv_beq(1, 2, 16), 32'h40); pred_taken = 0; stall = 1;
    br("stall: no redirect, no update", 0, 32'h50, 0, 1, 32'h50);
    stall = 0; exe_redirect = 1;
    br("exe_redirect: no redirect, no update (wrong path)", 0, 32'h50, 0, 1, 32'h50);
    exe_redirect = 0;

    // forwarding to the comparator (HR-04): x1 = 5, x3 = 7
    set_instr(rv_beq(1, 3, 16), 32'h40); pred_taken = 0;
    br("beq x1,x3 from register file: not taken", 0, 32'h44, 1, 0, 32'h50);
    fwd_br_b = 1; mem_fwd_data = 32'd5;
    br("fwd_br_b = 1 (EX/MEM = 5): taken", 1, 32'h50, 1, 1, 32'h50);
    fwd_br_b = 0; fwd_br_a = 1; mem_fwd_data = 32'd7;
    br("fwd_br_a = 1 (EX/MEM = 7): taken", 1, 32'h50, 1, 1, 32'h50);
    fwd_br_a = 0;

    // BTB hit on a non-branch: redirect to PC+4, no update (defensive)
    set_instr(rv_addi(1, 1, 1), 32'h100); pred_taken = 1; pred_target = 32'h200;
    br("non-branch predicted taken -> redirect PC+4, no update", 1, 32'h104, 0, 0, 32'h101);

    // bubble / flushed NOP (BP-09)
    set_instr(32'h0000_0013, 32'h0); pred_taken = 0; pred_target = 0;
    br("NOP in ID: nothing", 0, 32'h4, 0, 0, 32'h0);

    report("id_stage_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
