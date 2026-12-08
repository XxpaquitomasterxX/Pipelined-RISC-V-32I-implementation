// =============================================================================
// register.sv  (Level 4, Modified - Section 4.5.1)
// Generic WIDTH-bit register with chip enable, write enable, read enable and
// synchronous clear. Used for the PC, every pipeline register field and every
// BHT/BTB entry (SR-13).
// Priority: async reset > sync clear > (cen & wr) load > hold.
// =============================================================================
`timescale 1ns/1ps
module register #(
  parameter int             WIDTH       = 32,
  parameter logic [WIDTH-1:0] CLEAR_VALUE = '0
) (
  input  logic             i_clk,
  input  logic             i_rst_n,   // asynchronous, active low
  input  logic             i_cen,     // chip enable (0: hold, ignore i_wr / i_data)
  input  logic             i_wr,      // write enable
  input  logic             i_clr,     // synchronous clear, ignores i_cen (flush wins)
  input  logic             i_rd,      // read enable (0: o_data = high-Z)
  input  logic [WIDTH-1:0] i_data,
  output logic [WIDTH-1:0] o_data
);

  logic [WIDTH-1:0] q;

  always_ff @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n)          q <= CLEAR_VALUE;
    else if (i_clr)        q <= CLEAR_VALUE;   // flush wins over stall (D-08)
    else if (i_cen && i_wr) q <= i_data;
  end

  assign o_data = i_rd ? q : {WIDTH{1'bz}};

endmodule
