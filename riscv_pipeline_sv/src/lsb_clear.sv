// =============================================================================
// lsb_clear.sv  (Level 4, Reused from v0.7 - Section 4.4.8 of v0.7)
// o_data = i_data with bit 0 cleared when i_clr = 1 (JALR target), else i_data.
// =============================================================================
`timescale 1ns/1ps
module lsb_clear #(
  parameter int WIDTH = 32
) (
  input  logic [WIDTH-1:0] i_data,
  input  logic             i_clr,
  output logic [WIDTH-1:0] o_data
);

  assign o_data = {i_data[WIDTH-1:1], i_data[0] & ~i_clr};

endmodule
