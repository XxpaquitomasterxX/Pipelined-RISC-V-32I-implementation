// =============================================================================
// branch_cmp.sv  (Level 4, New - Section 4.5.6)
// Branch comparator in ID. Same flag definitions as the ALU so that
// jump_branch_decoder is reused unchanged.
// =============================================================================
`timescale 1ns/1ps
module branch_cmp #(
  parameter int WIDTH = 32
) (
  input  logic [WIDTH-1:0] i_a,
  input  logic [WIDTH-1:0] i_b,
  output logic             o_eq,
  output logic             o_lt,
  output logic             o_ltu
);

  assign o_eq  = (i_a == i_b);
  assign o_lt  = ($signed(i_a) < $signed(i_b));
  assign o_ltu = (i_a < i_b);

endmodule
