// =============================================================================
// adder_tb.sv - testbench for adder (o_sum = i_a + i_b, no carry; WIDTH param)
// =============================================================================
`timescale 1ns/1ps
module adder_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;
  logic [31:0] a, b, s;
  logic [7:0]  a8, b8, s8;

  adder dut_adder (.i_a(a), .i_b(b), .o_sum(s));
  adder #(.WIDTH(8)) dut_adder_w8 (.i_a(a8), .i_b(b8), .o_sum(s8));

  task automatic run_tests();
    a = 32'd0;          b = 32'd4;          #1 error_count += check("0 + 4 (PC+4)",       s, 32'd4);
    a = 32'h0000_0FFC;  b = 32'd4;          #1 error_count += check("0xFFC + 4",          s, 32'h0000_1000);
    a = 32'h0000_0100;  b = 32'hFFFF_FFF0;  #1 error_count += check("0x100 + (-16)",      s, 32'h0000_00F0);
    a = 32'hFFFF_FFFF;  b = 32'd1;          #1 error_count += check("wraparound, no carry", s, 32'h0);
    a = 32'h7FFF_FFFF;  b = 32'd1;          #1 error_count += check("signed overflow wraps", s, 32'h8000_0000);
    a8 = 8'hF0; b8 = 8'h20;                 #1 error_count += check("WIDTH=8 wraparound", s8, 8'h10);
    report("adder_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
