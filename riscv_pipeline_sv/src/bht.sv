// =============================================================================
// bht.sv  (Level 4, New - Sections 8.10, 12.2, 12.4)
// Branch History Table: 2**IDX_W one-bit last-time entries (1 = Taken).
// Each entry is a generic register (WIDTH = 1, CLEAR_VALUE = 0) enabled when
// i_wr_en and i_wr_idx selects it. A generic mux (NUM_INPUTS = ENTRIES) reads
// the entry combinationally. Reset: all Not Taken (BR-01).
// =============================================================================
`timescale 1ns/1ps
module bht #(
  parameter int IDX_W = 6
) (
  input  logic             i_clk,
  input  logic             i_rst_n,
  input  logic [IDX_W-1:0] i_rd_idx,
  output logic             o_taken,
  input  logic             i_wr_en,
  input  logic [IDX_W-1:0] i_wr_idx,
  input  logic             i_wr_taken
);

  localparam int ENTRIES = 2 ** IDX_W;

  wire [ENTRIES-1:0] bht_array;   // outputs of the entry registers

  genvar e;
  generate
    for (e = 0; e < ENTRIES; e++) begin : g_entry
      register #(.WIDTH(1), .CLEAR_VALUE(1'b0)) u_entry (
        .i_clk  (i_clk),
        .i_rst_n(i_rst_n),
        .i_cen  (i_wr_en && (i_wr_idx == IDX_W'(e))),
        .i_wr   (1'b1),
        .i_clr  (1'b0),
        .i_rd   (1'b1),
        .i_data (i_wr_taken),
        .o_data (bht_array[e])
      );
    end
  endgenerate

  mux #(.WIDTH(1), .NUM_INPUTS(ENTRIES)) u_rd_mux (
    .i_d  (bht_array),
    .i_sel(i_rd_idx),
    .o_y  (o_taken)
  );

endmodule
