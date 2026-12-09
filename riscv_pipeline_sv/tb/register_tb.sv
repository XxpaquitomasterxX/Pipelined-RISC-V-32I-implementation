// =============================================================================
// register_tb.sv - testbench for register (spec Section 4.5.1, Table 4.11)
// Checks: async reset loads CLEAR_VALUE, load on cen & wr, hold on cen = 0 or
// wr = 0, synchronous clear regardless of cen (flush wins), clear priority over
// load, high-Z when i_rd = 0, non-zero CLEAR_VALUE.
// =============================================================================
`timescale 1ns/1ps
module register_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;

  logic        clk = 1'b0;
  logic        rst_n;
  logic        cen, wr, clr, rd;
  logic [31:0] d32, q32;
  logic [7:0]  d8,  q8;

  always #5 clk = ~clk;

  // Default parameters: WIDTH = 32, CLEAR_VALUE = 0
  register dut_register (
    .i_clk(clk), .i_rst_n(rst_n), .i_cen(cen), .i_wr(wr), .i_clr(clr), .i_rd(rd),
    .i_data(d32), .o_data(q32)
  );

  // WIDTH = 8 with a non-zero CLEAR_VALUE (as IF/ID instr uses the NOP)
  register #(.WIDTH(8), .CLEAR_VALUE(8'hA5)) dut_register_cv (
    .i_clk(clk), .i_rst_n(rst_n), .i_cen(cen), .i_wr(wr), .i_clr(clr), .i_rd(rd),
    .i_data(d8), .o_data(q8)
  );

  task automatic tick(); @(posedge clk); #1; endtask

  task automatic run_tests();
    // ---- asynchronous reset (no clock edge needed)
    @(negedge clk);
    cen = 1; wr = 1; clr = 0; rd = 1; d32 = 32'hDEAD_BEEF; d8 = 8'h11;
    rst_n = 1; #1 rst_n = 0; #1;
    error_count += check("reset -> CLEAR_VALUE (0)",   q32, 32'h0);
    error_count += check("reset -> CLEAR_VALUE (A5)",  q8,  8'hA5);
    tick();
    error_count += check("reset holds over clock edge", q32, 32'h0);
    @(negedge clk); rst_n = 1;

    // ---- load
    d32 = 32'h1234_5678; d8 = 8'h3C; tick();
    error_count += check("load on cen&wr (32)", q32, 32'h1234_5678);
    error_count += check("load on cen&wr (8)",  q8,  8'h3C);
    @(negedge clk); d32 = 32'hCAFE_0000;
    #1 error_count += check("no change before the edge", q32, 32'h1234_5678);

    // ---- hold with cen = 0 (ignores wr and data)
    cen = 0; wr = 1; tick();
    error_count += check("hold when cen = 0", q32, 32'h1234_5678);

    // ---- hold with wr = 0
    @(negedge clk); cen = 1; wr = 0; tick();
    error_count += check("hold when wr = 0", q32, 32'h1234_5678);

    // ---- synchronous clear, even with cen = 0 (flush wins over stall)
    @(negedge clk); cen = 0; wr = 1; clr = 1;
    #1 error_count += check("clear is synchronous (not yet)", q32, 32'h1234_5678);
    tick();
    error_count += check("clear with cen = 0 (32)", q32, 32'h0);
    error_count += check("clear with cen = 0 (8)",  q8,  8'hA5);

    // ---- clear has priority over load
    @(negedge clk); cen = 1; wr = 1; clr = 0; d32 = 32'h0000_00FF; d8 = 8'h77; tick();
    @(negedge clk); clr = 1; d32 = 32'hFFFF_FFFF; d8 = 8'h00; tick();
    error_count += check("clear beats load (32)", q32, 32'h0);
    error_count += check("clear beats load (8)",  q8,  8'hA5);

    // ---- read enable
    @(negedge clk); clr = 0; d32 = 32'hA5A5_5A5A; tick();
    rd = 0; #1;
    error_count += check("i_rd = 0 -> high-Z", q32, {32{1'bz}});
    rd = 1; #1;
    error_count += check("i_rd = 1 -> stored value", q32, 32'hA5A5_5A5A);

    // ---- asynchronous reset in the middle of a cycle
    @(negedge clk); #2 rst_n = 0; #1;
    error_count += check("async reset mid-cycle", q32, 32'h0);
    rst_n = 1;

    report("register_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
