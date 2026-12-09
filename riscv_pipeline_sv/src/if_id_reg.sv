// =============================================================================
// if_id_reg.sv  (Level 2 pipeline register - Section 4.3, Tables 4.7 / 4.8)
// Fields: instr (32, clears to NOP 0x0000_0013), pc, pc_plus4, pred_taken,
// pred_target (129 bits). i_cen = ~stall, i_clr = exe_redirect | id_redirect.
// =============================================================================
`timescale 1ns/1ps
module if_id_reg
  import riscv_pkg::*;
#(
  parameter int WIDTH = 32
) (
  input  logic             i_clk,
  input  logic             i_rst_n,
  input  logic             i_cen,
  input  logic             i_clr,
  input  logic [31:0]      i_instr,
  input  logic [WIDTH-1:0] i_pc,
  input  logic [WIDTH-1:0] i_pc_plus4,
  input  logic             i_pred_taken,
  input  logic [WIDTH-1:0] i_pred_target,
  output logic [31:0]      o_instr,
  output logic [WIDTH-1:0] o_pc,
  output logic [WIDTH-1:0] o_pc_plus4,
  output logic             o_pred_taken,
  output logic [WIDTH-1:0] o_pred_target
);

  register #(.WIDTH(32), .CLEAR_VALUE(riscv_pkg::NOP_INSTR)) u_instr_reg (
    .i_clk(i_clk), .i_rst_n(i_rst_n), .i_cen(i_cen), .i_wr(1'b1), .i_clr(i_clr),
    .i_rd(1'b1), .i_data(i_instr), .o_data(o_instr)
  );
  register #(.WIDTH(WIDTH)) u_pc_reg (
    .i_clk(i_clk), .i_rst_n(i_rst_n), .i_cen(i_cen), .i_wr(1'b1), .i_clr(i_clr),
    .i_rd(1'b1), .i_data(i_pc), .o_data(o_pc)
  );
  register #(.WIDTH(WIDTH)) u_pc_plus4_reg (
    .i_clk(i_clk), .i_rst_n(i_rst_n), .i_cen(i_cen), .i_wr(1'b1), .i_clr(i_clr),
    .i_rd(1'b1), .i_data(i_pc_plus4), .o_data(o_pc_plus4)
  );
  register #(.WIDTH(1)) u_pred_taken_reg (
    .i_clk(i_clk), .i_rst_n(i_rst_n), .i_cen(i_cen), .i_wr(1'b1), .i_clr(i_clr),
    .i_rd(1'b1), .i_data(i_pred_taken), .o_data(o_pred_taken)
  );
  register #(.WIDTH(WIDTH)) u_pred_target_reg (
    .i_clk(i_clk), .i_rst_n(i_rst_n), .i_cen(i_cen), .i_wr(1'b1), .i_clr(i_clr),
    .i_rd(1'b1), .i_data(i_pred_target), .o_data(o_pred_target)
  );

endmodule
