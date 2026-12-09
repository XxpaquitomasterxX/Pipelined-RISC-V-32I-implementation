// =============================================================================
// ex_mem_reg.sv  (Level 2 pipeline register - Section 4.3, Tables 4.7 / 4.8)
// 141 bits: control {reg_write, wb_sel, mem_write, mem_read}, funct3,
// alu_result, store_data, pc_plus4, pc_imm, rd. In the top level: i_cen = 1, i_clr = 0.
// =============================================================================
`timescale 1ns/1ps
module ex_mem_reg #(
  parameter int WIDTH = 32
) (
  input  logic             i_clk,
  input  logic             i_rst_n,
  input  logic             i_cen,
  input  logic             i_clr,
  input  logic             i_reg_write,
  input  logic [1:0]       i_wb_sel,
  input  logic             i_mem_write,
  input  logic             i_mem_read,
  input  logic [2:0]       i_funct3,
  input  logic [WIDTH-1:0] i_alu_result,
  input  logic [WIDTH-1:0] i_store_data,
  input  logic [WIDTH-1:0] i_pc_plus4,
  input  logic [WIDTH-1:0] i_pc_imm,
  input  logic [4:0]       i_rd,
  output logic             o_reg_write,
  output logic [1:0]       o_wb_sel,
  output logic             o_mem_write,
  output logic             o_mem_read,
  output logic [2:0]       o_funct3,
  output logic [WIDTH-1:0] o_alu_result,
  output logic [WIDTH-1:0] o_store_data,
  output logic [WIDTH-1:0] o_pc_plus4,
  output logic [WIDTH-1:0] o_pc_imm,
  output logic [4:0]       o_rd
);

  register #(.WIDTH(5)) u_control_reg (
    .i_clk(i_clk), .i_rst_n(i_rst_n), .i_cen(i_cen), .i_wr(1'b1), .i_clr(i_clr), .i_rd(1'b1),
    .i_data({i_reg_write, i_wb_sel, i_mem_write, i_mem_read}),
    .o_data({o_reg_write, o_wb_sel, o_mem_write, o_mem_read})
  );
  register #(.WIDTH(3)) u_funct3_reg (
    .i_clk(i_clk), .i_rst_n(i_rst_n), .i_cen(i_cen), .i_wr(1'b1), .i_clr(i_clr), .i_rd(1'b1),
    .i_data(i_funct3), .o_data(o_funct3)
  );
  register #(.WIDTH(WIDTH)) u_alu_result_reg (
    .i_clk(i_clk), .i_rst_n(i_rst_n), .i_cen(i_cen), .i_wr(1'b1), .i_clr(i_clr), .i_rd(1'b1),
    .i_data(i_alu_result), .o_data(o_alu_result)
  );
  register #(.WIDTH(WIDTH)) u_store_data_reg (
    .i_clk(i_clk), .i_rst_n(i_rst_n), .i_cen(i_cen), .i_wr(1'b1), .i_clr(i_clr), .i_rd(1'b1),
    .i_data(i_store_data), .o_data(o_store_data)
  );
  register #(.WIDTH(WIDTH)) u_pc_plus4_reg (
    .i_clk(i_clk), .i_rst_n(i_rst_n), .i_cen(i_cen), .i_wr(1'b1), .i_clr(i_clr), .i_rd(1'b1),
    .i_data(i_pc_plus4), .o_data(o_pc_plus4)
  );
  register #(.WIDTH(WIDTH)) u_pc_imm_reg (
    .i_clk(i_clk), .i_rst_n(i_rst_n), .i_cen(i_cen), .i_wr(1'b1), .i_clr(i_clr), .i_rd(1'b1),
    .i_data(i_pc_imm), .o_data(o_pc_imm)
  );
  register #(.WIDTH(5)) u_rd_reg (
    .i_clk(i_clk), .i_rst_n(i_rst_n), .i_cen(i_cen), .i_wr(1'b1), .i_clr(i_clr), .i_rd(1'b1),
    .i_data(i_rd), .o_data(o_rd)
  );

endmodule
