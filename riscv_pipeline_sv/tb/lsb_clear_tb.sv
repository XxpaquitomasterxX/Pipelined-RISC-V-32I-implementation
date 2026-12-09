// =============================================================================
// lsb_clear_tb.sv - testbench for lsb_clear (v0.7 Table 4.17)
// =============================================================================
`timescale 1ns/1ps
module lsb_clear_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;
  logic [31:0] d, q;
  logic        clr;

  lsb_clear dut_lsb_clear (.i_data(d), .i_clr(clr), .o_data(q));

  task automatic run_tests();
    d = 32'h0000_0041; clr = 0; #1 error_count += check("clr=0 odd passes",  q, 32'h0000_0041);
    d = 32'h0000_0041; clr = 1; #1 error_count += check("clr=1 odd cleared", q, 32'h0000_0040);
    d = 32'h0000_0040; clr = 1; #1 error_count += check("clr=1 even unchanged", q, 32'h0000_0040);
    d = 32'hFFFF_FFFF; clr = 1; #1 error_count += check("clr=1 all ones", q, 32'hFFFF_FFFE);
    d = 32'hFFFF_FFFF; clr = 0; #1 error_count += check("clr=0 all ones", q, 32'hFFFF_FFFF);
    report("lsb_clear_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
