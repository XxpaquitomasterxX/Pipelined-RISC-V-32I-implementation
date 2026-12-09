// =============================================================================
// id_ex_reg.sv  (Level 2 pipeline register - Section 4.3, Tables 4.7 / 4.8)
// 190 bits. Control group {reg_write, wb_sel, mem_write, mem_read, alu_ctrl,
// alu_src_b, jal, jalr} in one register; one register per remaining field.
// Clears to all 0 (bubble). In the top level: i_cen = 1, i_clr = stall | exe_redirect.
// =============================================================================
`timescale 1ns/1ps
module id_ex_reg #(
  parameter int WIDTH = 32
) (
  input  logic             i_clk,
  input  logic             i_rst_n,
  input  logic             i_cen,
  input  logic             i_clr,
  // control
  input  logic             i_reg_write,
  input  logic [1:0]       i_wb_sel,
  input  logic             i_mem_write,
  input  logic             i_mem_read,
  input  logic [3:0]       i_alu_ctrl,
  input  logic             i_alu_src_b,
  input  logic             i_jal,
  input  logic             i_jalr,
  input  logic [2:0]       i_funct3,
  // data
  input  logic [WIDTH-1:0] i_rs1_data,
  input  logic [WIDTH-1:0] i_rs2_data,
  input  logic [WIDTH-1:0] i_imm,
  input  logic [WIDTH-1:0] i_pc,
  input  logic [WIDTH-1:0] i_pc_plus4,
  input  logic [4:0]       i_rs1,
  input  logic [4:0]       i_rs2,
  input  logic [4:0]       i_rd,
  // outputs
  output logic             o_reg_write,
  output logic [1:0]       o_wb_sel,
  output logic             o_mem_write,
  output logic             o_mem_read,
  output logic [3:0]       o_alu_ctrl,
  output logic             o_alu_src_b,
  output logic             o_jal,
  output logic             o_jalr,
  output logic [2:0]       o_funct3,
  output logic [WIDTH-1:0] o_rs1_data,
  output logic [WIDTH-1:0] o_rs2_data,
  output logic [WIDTH-1:0] o_imm,
  output logic [WIDTH-1:0] o_pc,
  output logic [WIDTH-1:0] o_pc_plus4,
  output logic [4:0]       o_rs1,
  output logic [4:0]       o_rs2,
  output logic [4:0]       o_rd
);

  localparam int CTRL_W = 12;

  register #(.WIDTH(CTRL_W)) u_control_reg (
    .i_clk(i_clk), .i_rst_n(i_rst_n), .i_cen(i_cen), .i_wr(1'b1), .i_clr(i_clr), .i_rd(1'b1),
    .i_data({i_reg_write, i_wb_sel, i_mem_write, i_mem_read, i_alu_ctrl, i_alu_src_b, i_jal, i_jalr}),
    .o_data({o_reg_write, o_wb_sel, o_mem_write, o_mem_read, o_alu_ctrl, o_alu_src_b, o_jal, o_jalr})
  );
  register #(.WIDTH(3)) u_funct3_reg (
    .i_clk(i_clk), .i_rst_n(i_rst_n), .i_cen(i_cen), .i_wr(1'b1), .i_clr(i_clr), .i_rd(1'b1),
    .i_data(i_funct3), .o_data(o_funct3)
  );
  register #(.WIDTH(WIDTH)) u_rs1_data_reg (
    .i_clk(i_clk), .i_rst_n(i_rst_n), .i_cen(i_cen), .i_wr(1'b1), .i_clr(i_clr), .i_rd(1'b1),
    .i_data(i_rs1_data), .o_data(o_rs1_data)
  );
  register #(.WIDTH(WIDTH)) u_rs2_data_reg (
    .i_clk(i_clk), .i_rst_n(i_rst_n), .i_cen(i_cen), .i_wr(1'b1), .i_clr(i_clr), .i_rd(1'b1),
    .i_data(i_rs2_data), .o_data(o_rs2_data)
  );
  register #(.WIDTH(WIDTH)) u_imm_reg (
    .i_clk(i_clk), .i_rst_n(i_rst_n), .i_cen(i_cen), .i_wr(1'b1), .i_clr(i_clr), .i_rd(1'b1),
    .i_data(i_imm), .o_data(o_imm)
  );
  register #(.WIDTH(WIDTH)) u_pc_reg (
    .i_clk(i_clk), .i_rst_n(i_rst_n), .i_cen(i_cen), .i_wr(1'b1), .i_clr(i_clr), .i_rd(1'b1),
    .i_data(i_pc), .o_data(o_pc)
  );
  register #(.WIDTH(WIDTH)) u_pc_plus4_reg (
    .i_clk(i_clk), .i_rst_n(i_rst_n), .i_cen(i_cen), .i_wr(1'b1), .i_clr(i_clr), .i_rd(1'b1),
    .i_data(i_pc_plus4), .o_data(o_pc_plus4)
  );
  register #(.WIDTH(5)) u_rs1_reg (
    .i_clk(i_clk), .i_rst_n(i_rst_n), .i_cen(i_cen), .i_wr(1'b1), .i_clr(i_clr), .i_rd(1'b1),
    .i_data(i_rs1), .o_data(o_rs1)
  );
  register #(.WIDTH(5)) u_rs2_reg (
    .i_clk(i_clk), .i_rst_n(i_rst_n), .i_cen(i_cen), .i_wr(1'b1), .i_clr(i_clr), .i_rd(1'b1),
    .i_data(i_rs2), .o_data(o_rs2)
  );
  register #(.WIDTH(5)) u_rd_reg (
    .i_clk(i_clk), .i_rst_n(i_rst_n), .i_cen(i_cen), .i_wr(1'b1), .i_clr(i_clr), .i_rd(1'b1),
    .i_data(i_rd), .o_data(o_rd)
  );

endmodule
