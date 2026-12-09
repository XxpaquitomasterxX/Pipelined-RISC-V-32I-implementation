// =============================================================================
// mux.sv  (Level 4, Reused from v0.7)
// Generic combinational multiplexer with NUM_INPUTS inputs of WIDTH bits
// (SR-12). The inputs are packed in i_d: i_d[0] is d0, i_d[1] is d1, ...
// Connect them with a concatenation, highest input first:
//     .i_d({d3, d2, d1, d0})
// The select is $clog2(NUM_INPUTS) bits wide. A select code with no input
// (for example code 11 in a 3:1 mux) returns d0 (Section 4.5.2).
// =============================================================================
`timescale 1ns/1ps
module mux #(
  parameter int WIDTH      = 32,
  parameter int NUM_INPUTS = 2,
  parameter int SEL_W      = (NUM_INPUTS > 1) ? $clog2(NUM_INPUTS) : 1
) (
  input  logic [NUM_INPUTS-1:0][WIDTH-1:0] i_d,
  input  logic [SEL_W-1:0]                 i_sel,
  output logic [WIDTH-1:0]                 o_y
);

  always_comb begin
    o_y = i_d[0];
    for (int k = 0; k < NUM_INPUTS; k++) begin
      if (i_sel == SEL_W'(k)) o_y = i_d[k];
    end
  end

endmodule
