// =============================================================================
// btb.sv  (Level 4, New - Sections 8.10, 12.3, 12.4)
// Branch Target Buffer: 2**IDX_W entries of {valid, tag, target}, each field a
// generic register (CLEAR_VALUE = 0). Generic muxes read the selected entry.
// o_hit = valid[idx] & (tag[idx] == i_rd_tag). A write sets valid = 1 and
// stores tag and target. Reset clears every valid bit (BR-02).
// =============================================================================
`timescale 1ns/1ps
module btb #(
  parameter int WIDTH = 32,
  parameter int IDX_W = 6,
  parameter int TAG_W = 4
) (
  input  logic             i_clk,
  input  logic             i_rst_n,
  input  logic [IDX_W-1:0] i_rd_idx,
  input  logic [TAG_W-1:0] i_rd_tag,
  output logic             o_hit,
  output logic [WIDTH-1:0] o_target,
  input  logic             i_wr_en,
  input  logic [IDX_W-1:0] i_wr_idx,
  input  logic [TAG_W-1:0] i_wr_tag,
  input  logic [WIDTH-1:0] i_wr_target
);

  localparam int ENTRIES = 2 ** IDX_W;

  wire [ENTRIES-1:0]             valid_array;
  wire [ENTRIES-1:0][TAG_W-1:0]  tag_array;
  wire [ENTRIES-1:0][WIDTH-1:0]  target_array;

  logic             valid_rd;
  logic [TAG_W-1:0] tag_rd;

  genvar e;
  generate
    for (e = 0; e < ENTRIES; e++) begin : g_entry
      logic entry_we;
      assign entry_we = i_wr_en && (i_wr_idx == IDX_W'(e));

      register #(.WIDTH(1), .CLEAR_VALUE(1'b0)) u_valid (
        .i_clk(i_clk), .i_rst_n(i_rst_n), .i_cen(entry_we), .i_wr(1'b1),
        .i_clr(1'b0), .i_rd(1'b1), .i_data(1'b1), .o_data(valid_array[e])
      );
      register #(.WIDTH(TAG_W), .CLEAR_VALUE('0)) u_tag (
        .i_clk(i_clk), .i_rst_n(i_rst_n), .i_cen(entry_we), .i_wr(1'b1),
        .i_clr(1'b0), .i_rd(1'b1), .i_data(i_wr_tag), .o_data(tag_array[e])
      );
      register #(.WIDTH(WIDTH), .CLEAR_VALUE('0)) u_target (
        .i_clk(i_clk), .i_rst_n(i_rst_n), .i_cen(entry_we), .i_wr(1'b1),
        .i_clr(1'b0), .i_rd(1'b1), .i_data(i_wr_target), .o_data(target_array[e])
      );
    end
  endgenerate

  mux #(.WIDTH(1), .NUM_INPUTS(ENTRIES)) u_valid_mux (
    .i_d(valid_array), .i_sel(i_rd_idx), .o_y(valid_rd)
  );
  mux #(.WIDTH(TAG_W), .NUM_INPUTS(ENTRIES)) u_tag_mux (
    .i_d(tag_array), .i_sel(i_rd_idx), .o_y(tag_rd)
  );
  mux #(.WIDTH(WIDTH), .NUM_INPUTS(ENTRIES)) u_target_mux (
    .i_d(target_array), .i_sel(i_rd_idx), .o_y(o_target)
  );

  assign o_hit = valid_rd & (tag_rd == i_rd_tag);

endmodule
