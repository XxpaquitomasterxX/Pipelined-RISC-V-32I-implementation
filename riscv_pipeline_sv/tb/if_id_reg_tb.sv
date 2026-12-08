// =============================================================================
// if_id_reg_tb.sv - testbench for if_id_reg (Section 4.3, Tables 4.7 / 4.8;
// D-08, PR-01, PR-02, PR-03, TR-03)
// Reset / flush: instr = NOP 0x0000_0013, other fields 0. Stall (cen = 0)
// holds. Flush wins over stall.
// =============================================================================
`timescale 1ns/1ps
module if_id_reg_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;

  logic        clk = 1'b0;
  logic        rst_n, cen, clr;
  logic [31:0] i_instr, i_pc, i_pc4, i_ptgt;
  logic        i_ptk;
  logic [31:0] o_instr, o_pc, o_pc4, o_ptgt;
  logic        o_ptk;

  localparam logic [31:0] NOP = 32'h0000_0013;

  always #5 clk = ~clk;

  if_id_reg dut_if_id_reg (
    .i_clk(clk), .i_rst_n(rst_n), .i_cen(cen), .i_clr(clr),
    .i_instr(i_instr), .i_pc(i_pc), .i_pc_plus4(i_pc4), .i_pred_taken(i_ptk), .i_pred_target(i_ptgt),
    .o_instr(o_instr), .o_pc(o_pc), .o_pc_plus4(o_pc4), .o_pred_taken(o_ptk), .o_pred_target(o_ptgt)
  );

  task automatic expect_all(input string name, input logic [31:0] ins, input logic [31:0] p,
                            input logic [31:0] p4, input logic pt, input logic [31:0] tg);
    error_count += check({name, ": instr"},       o_instr, ins);
    error_count += check({name, ": pc"},          o_pc,    p);
    error_count += check({name, ": pc_plus4"},    o_pc4,   p4);
    error_count += check({name, ": pred_taken"},  o_ptk,   pt);
    error_count += check({name, ": pred_target"}, o_ptgt,  tg);
  endtask

  task automatic drive(input logic [31:0] ins, input logic [31:0] p, input logic pt,
                       input logic [31:0] tg);
    i_instr = ins; i_pc = p; i_pc4 = p + 4; i_ptk = pt; i_ptgt = tg;
  endtask

  task automatic run_tests();
    cen = 1; clr = 0; drive(32'h00A0_0513, 32'h20, 1, 32'h80);
    rst_n = 1; #1 rst_n = 0; #2;
    expect_all("reset", NOP, 0, 0, 0, 0);
    @(negedge clk); rst_n = 1;

    @(posedge clk); #1;
    expect_all("load", 32'h00A0_0513, 32'h20, 32'h24, 1, 32'h80);

    @(negedge clk); cen = 0; drive(32'h1111_1111, 32'h40, 0, 32'h0);
    @(posedge clk); #1;
    expect_all("stall holds (cen = 0)", 32'h00A0_0513, 32'h20, 32'h24, 1, 32'h80);

    @(negedge clk); cen = 0; clr = 1;
    @(posedge clk); #1;
    expect_all("flush wins over stall", NOP, 0, 0, 0, 0);

    @(negedge clk); cen = 1; clr = 0; drive(32'h0040_0093, 32'h44, 0, 32'h0);
    @(posedge clk); #1;
    expect_all("load after flush", 32'h0040_0093, 32'h44, 32'h48, 0, 32'h0);

    @(negedge clk); cen = 1; clr = 1; drive(32'h2222_2222, 32'h48, 1, 32'h4);
    @(posedge clk); #1;
    expect_all("flush with cen = 1", NOP, 0, 0, 0, 0);
    report("if_id_reg_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
