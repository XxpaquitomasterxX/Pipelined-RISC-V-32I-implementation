// =============================================================================
// forwarding_unit_tb.sv - testbench for forwarding_unit (Section 11: 11.2,
// 11.3, 11.5; Table 11.2; HR-03, HR-04, HR-06; FW-xx at unit level)
// Expected vector = {fwd_a[1:0], fwd_b[1:0], fwd_br_a, fwd_br_b}
// =============================================================================
`timescale 1ns/1ps
module forwarding_unit_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;

  logic [4:0] rs1_ex, rs2_ex, rs1_id, rs2_id, rd_mem, rd_wb;
  logic       rw_mem, rw_wb;
  logic [1:0] fwd_a, fwd_b;
  logic       fwd_br_a, fwd_br_b;

  forwarding_unit dut_forwarding_unit (
    .i_rs1_ex(rs1_ex), .i_rs2_ex(rs2_ex), .i_rs1_id(rs1_id), .i_rs2_id(rs2_id),
    .i_rd_mem(rd_mem), .i_reg_write_mem(rw_mem), .i_rd_wb(rd_wb), .i_reg_write_wb(rw_wb),
    .o_fwd_a(fwd_a), .o_fwd_b(fwd_b), .o_fwd_br_a(fwd_br_a), .o_fwd_br_b(fwd_br_b)
  );

  task automatic idle();
    rs1_ex = 5'd10; rs2_ex = 5'd11; rs1_id = 5'd12; rs2_id = 5'd13;
    rd_mem = 5'd20; rd_wb = 5'd21; rw_mem = 1; rw_wb = 1;
  endtask

  task automatic expect_out(input string name, input logic [5:0] exp);
    #1 error_count += check(name, {fwd_a, fwd_b, fwd_br_a, fwd_br_b}, exp);
  endtask

  task automatic run_tests();
    idle(); expect_out("no dependency", 6'b00_00_0_0);

    idle(); rd_mem = 5'd10;                expect_out("FW-01 EX/MEM -> A (10)", 6'b10_00_0_0);
    idle(); rd_mem = 5'd11;                expect_out("FW-05 EX/MEM -> B / store data (10)", 6'b00_10_0_0);
    idle(); rd_wb  = 5'd11;                expect_out("FW-02 MEM/WB -> B (01)", 6'b00_01_0_0);
    idle(); rd_wb  = 5'd10;                expect_out("MEM/WB -> A (01)", 6'b01_00_0_0);
    idle(); rd_mem = 5'd10; rd_wb = 5'd10; expect_out("FW-03 both match: EX/MEM wins", 6'b10_00_0_0);
    idle(); rs1_ex = 5'd7; rs2_ex = 5'd7; rd_mem = 5'd7;
                                           expect_out("same register on A and B", 6'b10_10_0_0);
    idle(); rs1_ex = 5'd7; rs2_ex = 5'd8; rd_mem = 5'd8; rd_wb = 5'd7;
                                           expect_out("A from MEM/WB, B from EX/MEM", 6'b01_10_0_0);
    idle(); rd_mem = 5'd10; rw_mem = 0;    expect_out("EX/MEM does not write: no forward", 6'b00_00_0_0);
    idle(); rd_mem = 5'd10; rw_mem = 0; rd_wb = 5'd10;
                                           expect_out("EX/MEM not writing, MEM/WB matches", 6'b01_00_0_0);
    idle(); rd_wb = 5'd11; rw_wb = 0;      expect_out("MEM/WB does not write: no forward", 6'b00_00_0_0);
    idle(); rs1_ex = 0; rs2_ex = 0; rd_mem = 0; rd_wb = 0;
                                           expect_out("FW-04 / HR-06 x0 never forwarded", 6'b00_00_0_0);

    // branch comparator in ID (11.5): only EX/MEM
    idle(); rd_mem = 5'd12;                expect_out("FW-08 EX/MEM -> branch A", 6'b00_00_1_0);
    idle(); rd_mem = 5'd13;                expect_out("EX/MEM -> branch B", 6'b00_00_0_1);
    idle(); rs1_id = 5'd5; rs2_id = 5'd5; rd_mem = 5'd5;
                                           expect_out("EX/MEM -> branch A and B", 6'b00_00_1_1);
    idle(); rd_wb = 5'd12;                 expect_out("MEM/WB match: no branch forward (RF bypass)", 6'b00_00_0_0);
    idle(); rd_mem = 5'd12; rw_mem = 0;    expect_out("EX/MEM not writing: no branch forward", 6'b00_00_0_0);
    idle(); rs1_id = 0; rd_mem = 0;        expect_out("x0 never forwarded to branch", 6'b00_00_0_0);
    report("forwarding_unit_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
