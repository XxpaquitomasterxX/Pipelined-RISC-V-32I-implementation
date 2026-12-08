// =============================================================================
// if_stage.sv  (Level 2 - Sections 4.2.1, 4.4.1)
// PC register, instruction memory, PC+4 adder, next-PC 4:1 mux and
// next_pc_ctrl. Next-PC priority (PR-04): EXE redirect > ID redirect >
// BTB prediction > PC+4.
// =============================================================================
`timescale 1ns/1ps
module if_stage
  import riscv_pkg::*;
#(
  parameter int WIDTH  = 32,
  parameter int ADDR_W = 12
) (
  input  logic             i_clk,
  input  logic             i_rst_n,
  input  logic             i_pc_en,
  input  logic             i_pred_taken,
  input  logic [WIDTH-1:0] i_pred_target,
  input  logic             i_id_redirect,
  input  logic [WIDTH-1:0] i_id_redirect_pc,
  input  logic             i_exe_redirect,
  input  logic [WIDTH-1:0] i_exe_target,
  output logic [WIDTH-1:0] o_pc,
  output logic [WIDTH-1:0] o_pc_plus4,
  output logic [31:0]      o_instr
);

  logic [1:0]       npc_sel;
  logic [WIDTH-1:0] next_pc;

  // PC register: i_cen = i_pc_en, i_wr = 1, i_rd = 1, i_clr = 0
  register #(.WIDTH(WIDTH), .CLEAR_VALUE('0)) u_pc_reg (
    .i_clk  (i_clk),
    .i_rst_n(i_rst_n),
    .i_cen  (i_pc_en),
    .i_wr   (1'b1),
    .i_clr  (1'b0),
    .i_rd   (1'b1),
    .i_data (next_pc),
    .o_data (o_pc)
  );

  // Instruction memory: word mode, read only
  mem #(.ADDR_W(ADDR_W), .DEPTH(2 ** ADDR_W)) u_imem (
    .i_clk  (i_clk),
    .i_addr (o_pc[ADDR_W-1:0]),
    .i_wr   (1'b0),
    .i_rd   (1'b1),
    .i_mode (riscv_pkg::MODE_WORD),
    .i_wdata(32'b0),
    .o_rdata(o_instr)
  );

  // PC + 4
  adder #(.WIDTH(WIDTH)) u_pc_plus4_adder (
    .i_a  (o_pc),
    .i_b  (WIDTH'(4)),
    .o_sum(o_pc_plus4)
  );

  next_pc_ctrl u_next_pc_ctrl (
    .i_exe_redirect(i_exe_redirect),
    .i_id_redirect (i_id_redirect),
    .i_pred_taken  (i_pred_taken),
    .o_npc_sel     (npc_sel)
  );

  // Next-PC mux: 00 PC+4, 01 pred_target, 10 id_redirect_pc, 11 exe_target
  mux #(.WIDTH(WIDTH), .NUM_INPUTS(4)) u_next_pc_mux (
    .i_d  ({i_exe_target, i_id_redirect_pc, i_pred_target, o_pc_plus4}),
    .i_sel(npc_sel),
    .o_y  (next_pc)
  );

endmodule
