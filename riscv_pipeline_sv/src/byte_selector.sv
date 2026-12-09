// =============================================================================
// byte_selector.sv  (Level 4, Reused from v0.7 - Section 4.4.10 of v0.7)
// funct3 -> memory access mode (Table 8.4): byte 00, half 01, word 10.
// SB/LB/LBU -> 00, SH/LH/LHU -> 01, SW/LW -> 10. funct3[1:0] = 11 gives the
// "not allowed" mode 11, which the memory ignores.
// =============================================================================
`timescale 1ns/1ps
module byte_selector (
  input  logic [2:0] i_funct3,
  output logic [1:0] o_mode
);

  assign o_mode = i_funct3[1:0];

endmodule
