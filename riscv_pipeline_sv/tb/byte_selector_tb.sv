// =============================================================================
// byte_selector_tb.sv - testbench for byte_selector (Table 8.4, v0.7 Table 4.18)
// SB/LB/LBU -> 00, SH/LH/LHU -> 01, SW/LW -> 10
// =============================================================================
`timescale 1ns/1ps
module byte_selector_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;
  logic [2:0] funct3;
  logic [1:0] mode;

  byte_selector dut_byte_selector (.i_funct3(funct3), .o_mode(mode));

  task automatic run_tests();
    funct3 = 3'b000; #1 error_count += check("SB/LB  -> byte", mode, 2'b00);
    funct3 = 3'b001; #1 error_count += check("SH/LH  -> half", mode, 2'b01);
    funct3 = 3'b010; #1 error_count += check("SW/LW  -> word", mode, 2'b10);
    funct3 = 3'b100; #1 error_count += check("LBU    -> byte", mode, 2'b00);
    funct3 = 3'b101; #1 error_count += check("LHU    -> half", mode, 2'b01);
    report("byte_selector_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
