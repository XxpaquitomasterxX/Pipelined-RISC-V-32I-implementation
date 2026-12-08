// =============================================================================
// hazard_unit_tb.sv - testbench for hazard_unit (Section 10: 10.3 - 10.6;
// HR-01, HR-02, HR-06, PR-01, PR-03; Table 10.6; scenarios HZ-xx at unit level)
// Expected output vector = {stall, pc_en, if_id_en, if_id_clr, id_ex_clr}
// =============================================================================
`timescale 1ns/1ps
module hazard_unit_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;

  logic [4:0] rs1_id, rs2_id, rd_ex, rd_mem;
  logic       use_rs1, use_rs2, branch_id, reg_write_ex, mem_read_ex, mem_read_mem;
  logic       id_redirect, exe_redirect;
  logic       stall, pc_en, if_id_en, if_id_clr, id_ex_clr;

  hazard_unit dut_hazard_unit (
    .i_rs1_id(rs1_id), .i_rs2_id(rs2_id), .i_use_rs1_id(use_rs1), .i_use_rs2_id(use_rs2),
    .i_branch_id(branch_id), .i_rd_ex(rd_ex), .i_reg_write_ex(reg_write_ex),
    .i_mem_read_ex(mem_read_ex), .i_rd_mem(rd_mem), .i_mem_read_mem(mem_read_mem),
    .i_id_redirect(id_redirect), .i_exe_redirect(exe_redirect),
    .o_stall(stall), .o_pc_en(pc_en), .o_if_id_en(if_id_en), .o_if_id_clr(if_id_clr),
    .o_id_ex_clr(id_ex_clr)
  );

  localparam logic [4:0] NONE      = 5'b0_1_1_0_0;  // no hazard
  localparam logic [4:0] STALL     = 5'b1_0_0_0_1;  // stall only
  localparam logic [4:0] ID_RED    = 5'b0_1_1_1_0;  // id_redirect only
  localparam logic [4:0] EXE_RED   = 5'b0_1_1_1_1;  // exe_redirect, no stall
  localparam logic [4:0] EXE_STALL = 5'b1_1_0_1_1;  // exe_redirect and stall

  task automatic idle();
    rs1_id = 0; rs2_id = 0; use_rs1 = 0; use_rs2 = 0; branch_id = 0;
    rd_ex = 0; reg_write_ex = 0; mem_read_ex = 0; rd_mem = 0; mem_read_mem = 0;
    id_redirect = 0; exe_redirect = 0;
  endtask

  task automatic expect_out(input string name, input logic [4:0] exp);
    #1 error_count += check(name, {stall, pc_en, if_id_en, if_id_clr, id_ex_clr}, exp);
  endtask

  task automatic run_tests();
    idle(); expect_out("idle", NONE);

    // ---- load-use (10.3)
    idle(); mem_read_ex = 1; reg_write_ex = 1; rd_ex = 2; rs1_id = 2; use_rs1 = 1; rs2_id = 4; use_rs2 = 1;
    expect_out("HZ-01 lw x2; add x3,x2,x4 (rs1 match)", STALL);
    idle(); mem_read_ex = 1; reg_write_ex = 1; rd_ex = 2; rs1_id = 4; use_rs1 = 1; rs2_id = 2; use_rs2 = 1;
    expect_out("HZ-02 lw x2; add x3,x4,x2 (rs2 match)", STALL);
    idle(); mem_read_ex = 1; reg_write_ex = 1; rd_ex = 2; rs1_id = 1; use_rs1 = 1; rs2_id = 2; use_rs2 = 1;
    expect_out("HZ-03 lw x2; sw x2,4(x1) (store data)", STALL);
    idle(); mem_read_ex = 1; reg_write_ex = 1; rd_ex = 0; rs1_id = 0; use_rs1 = 1; rs2_id = 4; use_rs2 = 1;
    expect_out("HZ-04 lw x0; add x3,x0,x4 (x0)", NONE);
    idle(); mem_read_ex = 1; reg_write_ex = 1; rd_ex = 5; rs1_id = 2; use_rs1 = 1; rs2_id = 5; use_rs2 = 0;
    expect_out("HZ-11 lw x5; addi x3,x2,5 (rs2 field = imm)", NONE);
    idle(); mem_read_ex = 1; reg_write_ex = 1; rd_ex = 2; rs1_id = 2; use_rs1 = 0; rs2_id = 0; use_rs2 = 0;
    expect_out("HZ-12 lw x2; lui x3 (rs1 field = imm)", NONE);
    idle(); mem_read_ex = 0; reg_write_ex = 1; rd_ex = 2; rs1_id = 2; use_rs1 = 1;
    expect_out("ALU producer in EXE, non-branch consumer: forwarding, no stall", NONE);
    idle(); mem_read_mem = 1; rd_mem = 2; rs1_id = 2; use_rs1 = 1;
    expect_out("HZ-05 load in MEM, non-branch consumer: no stall", NONE);

    // ---- branch operand hazards (10.4)
    idle(); branch_id = 1; use_rs1 = 1; use_rs2 = 1; reg_write_ex = 1; rd_ex = 1; rs1_id = 1; rs2_id = 4;
    expect_out("HZ-06 add x1; beq x1,x4 (producer in EXE)", STALL);
    idle(); branch_id = 1; use_rs1 = 1; use_rs2 = 1; reg_write_ex = 1; rd_ex = 4; rs1_id = 1; rs2_id = 4;
    expect_out("branch rs2 matches producer in EXE", STALL);
    idle(); branch_id = 1; use_rs1 = 1; use_rs2 = 1; reg_write_ex = 0; rd_ex = 1; rs1_id = 1; rs2_id = 4;
    expect_out("EXE instruction does not write: no stall", NONE);
    idle(); branch_id = 1; use_rs1 = 1; use_rs2 = 1; reg_write_ex = 1; rd_ex = 0; rs1_id = 0; rs2_id = 0;
    expect_out("branch on x0 with rd_ex = 0: no stall", NONE);
    idle(); branch_id = 1; use_rs1 = 1; use_rs2 = 1; reg_write_ex = 1; mem_read_ex = 1; rd_ex = 1; rs1_id = 1;
    expect_out("HZ-07 cycle 1: lw x1 in EXE, beq x1 in ID", STALL);
    idle(); branch_id = 1; use_rs1 = 1; use_rs2 = 1; mem_read_mem = 1; rd_mem = 1; rs1_id = 1;
    expect_out("HZ-07 cycle 2 / HZ-08: lw x1 in MEM, beq x1 in ID", STALL);
    idle(); branch_id = 1; use_rs1 = 1; use_rs2 = 1; mem_read_mem = 1; rd_mem = 1; rs2_id = 1; rs1_id = 3;
    expect_out("load in MEM matches branch rs2", STALL);
    idle(); branch_id = 1; use_rs1 = 1; use_rs2 = 1; mem_read_mem = 0; rd_mem = 1; rs1_id = 1;
    expect_out("FW-08 ALU producer in MEM: forwarding, no stall", NONE);
    idle(); branch_id = 1; use_rs1 = 1; use_rs2 = 1; mem_read_mem = 1; rd_mem = 0; rs1_id = 0;
    expect_out("load to x0 in MEM: no stall", NONE);

    // ---- redirects and Table 10.6
    idle(); id_redirect = 1;
    expect_out("Table 10.6 row 3: id_redirect only", ID_RED);
    idle(); exe_redirect = 1;
    expect_out("Table 10.6 row 4: exe_redirect only", EXE_RED);
    idle(); exe_redirect = 1; id_redirect = 1;
    expect_out("Table 10.6 row 4: exe_redirect with id_redirect = 1", EXE_RED);
    idle(); exe_redirect = 1; branch_id = 1; use_rs1 = 1; use_rs2 = 1; reg_write_ex = 1; rd_ex = 1; rs1_id = 1;
    expect_out("Table 10.6 row 5 / HZ-09: stall and exe_redirect", EXE_STALL);
    report("hazard_unit_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
