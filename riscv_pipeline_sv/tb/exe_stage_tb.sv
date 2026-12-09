// =============================================================================
// exe_stage_tb.sv - testbench for exe_stage (Sections 4.2.3, 4.4.3, 11.3, 11.4,
// 12.8; Table 11.2; HR-03; D-04)
// =============================================================================
`timescale 1ns/1ps
module exe_stage_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;

  logic        reg_write, mem_write, mem_read, alu_src_b, jal, jalr;
  logic [1:0]  wb_sel, fwd_a, fwd_b;
  logic [3:0]  alu_ctrl;
  logic [2:0]  funct3;
  logic [31:0] rs1_data, rs2_data, imm, pc, pc_plus4, mem_fwd_data, wb_data;
  logic [4:0]  rd;
  logic [31:0] alu_result, store_data, pc_imm, o_pc_plus4, exe_target;
  logic        o_reg_write, o_mem_write, o_mem_read, exe_redirect;
  logic [1:0]  o_wb_sel;
  logic [2:0]  o_funct3;
  logic [4:0]  o_rd;

  exe_stage dut_exe_stage (
    .i_reg_write(reg_write), .i_mem_write(mem_write), .i_mem_read(mem_read), .i_wb_sel(wb_sel),
    .i_alu_ctrl(alu_ctrl), .i_alu_src_b(alu_src_b), .i_jal(jal), .i_jalr(jalr), .i_funct3(funct3),
    .i_rs1_data(rs1_data), .i_rs2_data(rs2_data), .i_imm(imm), .i_pc(pc), .i_pc_plus4(pc_plus4),
    .i_rd(rd), .i_fwd_a(fwd_a), .i_fwd_b(fwd_b), .i_mem_fwd_data(mem_fwd_data), .i_wb_data(wb_data),
    .o_alu_result(alu_result), .o_store_data(store_data), .o_pc_imm(pc_imm),
    .o_reg_write(o_reg_write), .o_mem_write(o_mem_write), .o_mem_read(o_mem_read),
    .o_wb_sel(o_wb_sel), .o_funct3(o_funct3), .o_pc_plus4(o_pc_plus4), .o_rd(o_rd),
    .o_exe_redirect(exe_redirect), .o_exe_target(exe_target)
  );

  task automatic run_tests();
    reg_write = 1; mem_write = 0; mem_read = 0; wb_sel = 2'b00; alu_ctrl = 4'b0000;
    alu_src_b = 1; jal = 0; jalr = 0; funct3 = 3'b010; rd = 5'd9;
    rs1_data = 32'h0000_1000; rs2_data = 32'h0000_2000; imm = 32'h0;
    pc = 32'h0000_0100; pc_plus4 = 32'h0000_0104;
    mem_fwd_data = 32'h0000_3000; wb_data = 32'h0000_4000; fwd_a = 2'b00; fwd_b = 2'b00;

    // ---- operand A forwarding (ALU = op_a + imm(0))
    fwd_a = 2'b00; #1 error_count += check("fwd_a 00 -> ID/EX rs1",       alu_result, 32'h1000);
    fwd_a = 2'b01; #1 error_count += check("fwd_a 01 -> MEM/WB wb_data",  alu_result, 32'h4000);
    fwd_a = 2'b10; #1 error_count += check("fwd_a 10 -> EX/MEM fwd data", alu_result, 32'h3000);
    fwd_a = 2'b11; #1 error_count += check("fwd_a 11 -> d0 (rs1)",        alu_result, 32'h1000);

    // ---- operand B forwarding: store data and ALU operand B (src_b = 0)
    fwd_a = 2'b00; alu_src_b = 0;
    fwd_b = 2'b00; #1 error_count += check("fwd_b 00 store_data", store_data, 32'h2000);
                      error_count += check("fwd_b 00 alu",        alu_result, 32'h3000);
    fwd_b = 2'b01; #1 error_count += check("fwd_b 01 store_data", store_data, 32'h4000);
                      error_count += check("fwd_b 01 alu",        alu_result, 32'h5000);
    fwd_b = 2'b10; #1 error_count += check("fwd_b 10 store_data", store_data, 32'h3000);
                      error_count += check("fwd_b 10 alu",        alu_result, 32'h4000);
    fwd_b = 2'b11; #1 error_count += check("fwd_b 11 store_data (d0)", store_data, 32'h2000);

    // ---- ALU src-B immediate and operation select
    fwd_b = 2'b10; alu_src_b = 1; imm = 32'hFFFF_FFF0;
    #1 error_count += check("src_b = 1 uses imm, not forwarded rs2", alu_result, 32'h0000_0FF0);
    error_count += check("store data still forwarded rs2 when src_b = 1", store_data, 32'h3000);
    alu_ctrl = 4'b0001; alu_src_b = 0; fwd_b = 2'b00;
    #1 error_count += check("SUB rs1 - rs2", alu_result, 32'hFFFF_F000);
    alu_ctrl = 4'b1010; alu_src_b = 1; imm = 32'h1234_5000;
    #1 error_count += check("PASS_B (LUI)", alu_result, 32'h1234_5000);

    // ---- pass-through
    error_count += check("pass {reg_write, mem_write, mem_read, wb_sel, funct3, rd}",
                         {o_reg_write, o_mem_write, o_mem_read, o_wb_sel, o_funct3, o_rd},
                         {1'b1, 1'b0, 1'b0, 2'b00, 3'b010, 5'd9});
    error_count += check("pass pc_plus4", o_pc_plus4, 32'h104);
    mem_write = 1; mem_read = 1; wb_sel = 2'b11; reg_write = 0; #1;
    error_count += check("pass control changed", {o_reg_write, o_mem_write, o_mem_read, o_wb_sel},
                         {1'b0, 1'b1, 1'b1, 2'b11});

    // ---- AUIPC: pc_imm = PC + imm, no redirect
    jal = 0; jalr = 0; imm = 32'h1234_5000; #1;
    error_count += check("AUIPC pc_imm = pc + imm", pc_imm, 32'h1234_5100);
    error_count += check("AUIPC no redirect", exe_redirect, 1'b0);

    // ---- JAL: redirect to PC + imm
    jal = 1; imm = 32'h0000_0020; #1;
    error_count += check("JAL redirect", exe_redirect, 1'b1);
    error_count += check("JAL target = pc + imm", exe_target, 32'h0000_0120);

    // ---- JAL with negative offset
    imm = 32'hFFFF_FFF8; #1;
    error_count += check("JAL backwards target", exe_target, 32'h0000_00F8);

    // ---- JALR: (forwarded rs1 + imm) with bit 0 cleared
    jal = 0; jalr = 1; fwd_a = 2'b10; mem_fwd_data = 32'h0000_0201; imm = 32'h4; #1;
    error_count += check("JALR redirect", exe_redirect, 1'b1);
    error_count += check("JALR pc_imm = rs1 + imm (adder output)", pc_imm, 32'h0000_0205);
    error_count += check("JALR target bit 0 cleared", exe_target, 32'h0000_0204);
    fwd_a = 2'b01; wb_data = 32'h0000_0040; imm = 32'h0; #1;
    error_count += check("JALR base forwarded from MEM/WB", exe_target, 32'h0000_0040);
    fwd_a = 2'b00; rs1_data = 32'h0000_0333; imm = 32'h0; #1;
    error_count += check("JALR base from ID/EX, odd -> cleared", exe_target, 32'h0000_0332);

    // ---- no jump
    jalr = 0; #1 error_count += check("no jump -> no redirect", exe_redirect, 1'b0);
    report("exe_stage_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
