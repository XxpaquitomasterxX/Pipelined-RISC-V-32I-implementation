// =============================================================================
// load_ext.sv  (Level 4, Reused from v0.7 - Section 8.6, Table 8.5)
// Selects the low bytes of the word read from data memory and extends them.
// =============================================================================
`timescale 1ns/1ps
module load_ext #(
  parameter int WIDTH = 32
) (
  input  logic [WIDTH-1:0] i_rdata,
  input  logic [2:0]       i_funct3,
  output logic [WIDTH-1:0] o_load_data
);

  always_comb begin
    case (i_funct3)
      3'b000:  o_load_data = {{(WIDTH-8){i_rdata[7]}},   i_rdata[7:0]};   // LB
      3'b001:  o_load_data = {{(WIDTH-16){i_rdata[15]}}, i_rdata[15:0]};  // LH
      3'b100:  o_load_data = {{(WIDTH-8){1'b0}},         i_rdata[7:0]};   // LBU
      3'b101:  o_load_data = {{(WIDTH-16){1'b0}},        i_rdata[15:0]};  // LHU
      default: o_load_data = i_rdata;                                     // LW, others
    endcase
  end

endmodule
