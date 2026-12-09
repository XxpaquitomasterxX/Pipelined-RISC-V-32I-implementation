// =============================================================================
// branch_prediction_unit.sv  (Level 2 - Section 12)
// Wrapper with one bht and one btb (D-07). Index = pc[IDX_W+1:2],
// tag = pc[ADDR_W-1:IDX_W+2]. pred_taken = btb_hit & bht_taken (BR-03).
// Update: BHT on every update, BTB only when the branch was taken (12.7).
// =============================================================================
`timescale 1ns/1ps
module branch_prediction_unit #(
  parameter int WIDTH  = 32,
  parameter int ADDR_W = 12,
  parameter int IDX_W  = 6,
  parameter int TAG_W  = ADDR_W - IDX_W - 2
) (
  input  logic             i_clk,
  input  logic             i_rst_n,
  input  logic [WIDTH-1:0] i_pc_if,
  output logic             o_pred_taken,
  output logic [WIDTH-1:0] o_pred_target,
  input  logic             i_upd_en,
  input  logic [WIDTH-1:0] i_upd_pc,
  input  logic             i_upd_taken,
  input  logic [WIDTH-1:0] i_upd_target
);

  logic [IDX_W-1:0] rd_idx, wr_idx;
  logic [TAG_W-1:0] rd_tag, wr_tag;
  logic             bht_taken, btb_hit;

  assign rd_idx = i_pc_if[IDX_W+1:2];
  assign rd_tag = i_pc_if[ADDR_W-1:IDX_W+2];
  assign wr_idx = i_upd_pc[IDX_W+1:2];
  assign wr_tag = i_upd_pc[ADDR_W-1:IDX_W+2];

  bht #(.IDX_W(IDX_W)) u_bht (
    .i_clk     (i_clk),
    .i_rst_n   (i_rst_n),
    .i_rd_idx  (rd_idx),
    .o_taken   (bht_taken),
    .i_wr_en   (i_upd_en),
    .i_wr_idx  (wr_idx),
    .i_wr_taken(i_upd_taken)
  );

  btb #(.WIDTH(WIDTH), .IDX_W(IDX_W), .TAG_W(TAG_W)) u_btb (
    .i_clk      (i_clk),
    .i_rst_n    (i_rst_n),
    .i_rd_idx   (rd_idx),
    .i_rd_tag   (rd_tag),
    .o_hit      (btb_hit),
    .o_target   (o_pred_target),
    .i_wr_en    (i_upd_en & i_upd_taken),
    .i_wr_idx   (wr_idx),
    .i_wr_tag   (wr_tag),
    .i_wr_target(i_upd_target)
  );

  assign o_pred_taken = btb_hit & bht_taken;

endmodule
