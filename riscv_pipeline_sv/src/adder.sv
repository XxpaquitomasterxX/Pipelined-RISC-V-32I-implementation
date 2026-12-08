// =============================================================================
// adder.sv  (Level 4, Reused from v0.7)
// Combinational WIDTH-bit adder, no carry in/out. o_sum = i_a + i_b.
// Instances: PC+4 (IF), branch target (ID), jump/AUIPC target (EXE).
// =============================================================================
`timescale 1ns/1ps
module adder #(
  parameter int WIDTH = 32
) (
  input  logic [WIDTH-1:0] i_a,
  input  logic [WIDTH-1:0] i_b,
  output logic [WIDTH-1:0] o_sum
);

  assign o_sum = i_a + i_b;

endmodule
