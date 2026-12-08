// =============================================================================
// mux_tb.sv - testbench for the generic mux (SR-12, Section 4.5.2)
// Instances: 2:1, 3:1 (code 11 returns d0), 4:1 and 64:1 (predictor read).
// =============================================================================
`timescale 1ns/1ps
module mux_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;

  logic [31:0] d0 = 32'hAAAA_0000, d1 = 32'hBBBB_1111, d2 = 32'hCCCC_2222, d3 = 32'hDDDD_3333;
  logic        sel2;
  logic [1:0]  sel3, sel4;
  logic [5:0]  sel64;
  logic [31:0] y2, y3, y4;
  logic [7:0]  y64;
  logic [63:0][7:0] d64;

  mux dut_mux (.i_d({d1, d0}), .i_sel(sel2), .o_y(y2));                                 // defaults: 2 x 32
  mux #(.WIDTH(32), .NUM_INPUTS(3))  dut_mux_3  (.i_d({d2, d1, d0}),     .i_sel(sel3),  .o_y(y3));
  mux #(.WIDTH(32), .NUM_INPUTS(4))  dut_mux_4  (.i_d({d3, d2, d1, d0}), .i_sel(sel4),  .o_y(y4));
  mux #(.WIDTH(8),  .NUM_INPUTS(64)) dut_mux_64 (.i_d(d64),              .i_sel(sel64), .o_y(y64));

  task automatic run_tests();
    sel2 = 0; #1 error_count += check("2:1 sel 0 -> d0", y2, d0);
    sel2 = 1; #1 error_count += check("2:1 sel 1 -> d1", y2, d1);

    sel3 = 2'b00; #1 error_count += check("3:1 sel 00 -> d0", y3, d0);
    sel3 = 2'b01; #1 error_count += check("3:1 sel 01 -> d1", y3, d1);
    sel3 = 2'b10; #1 error_count += check("3:1 sel 10 -> d2", y3, d2);
    sel3 = 2'b11; #1 error_count += check("3:1 sel 11 -> d0 (unused code)", y3, d0);

    sel4 = 2'b00; #1 error_count += check("4:1 sel 00 -> d0", y4, d0);
    sel4 = 2'b01; #1 error_count += check("4:1 sel 01 -> d1", y4, d1);
    sel4 = 2'b10; #1 error_count += check("4:1 sel 10 -> d2", y4, d2);
    sel4 = 2'b11; #1 error_count += check("4:1 sel 11 -> d3", y4, d3);

    for (int k = 0; k < 64; k++) d64[k] = 8'(k * 3 + 1);
    for (int k = 0; k < 64; k++) begin
      logic [7:0] exp8;
      exp8  = 8'(k * 3 + 1);
      sel64 = 6'(k); #1;
      error_count += check($sformatf("64:1 sel %0d", k), y64, exp8);
    end

    // output follows a data change combinationally
    sel2 = 1; d1 = 32'h1234_5678; #1 error_count += check("2:1 follows data", y2, 32'h1234_5678);

    report("mux_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
