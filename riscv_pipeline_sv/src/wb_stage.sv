// =============================================================================
// wb_stage.sv  (Level 2 - Sections 4.2.5, 4.4.5)
// 4:1 write-back mux: 00 alu_result, 01 load_data, 10 pc_plus4, 11 pc_imm.
// =============================================================================
`timescale 1ns/1ps
module wb_stage #(
  parameter int WIDTH = 32
) (
  input  logic             i_reg_write,
  input  logic [1:0]       i_wb_sel,
  input  logic [WIDTH-1:0] i_alu_result,
  input  logic [WIDTH-1:0] i_load_data,
  input  logic [WIDTH-1:0] i_pc_plus4,
  input  logic [WIDTH-1:0] i_pc_imm,
  input  logic [4:0]       i_rd,
  output logic [WIDTH-1:0] o_wb_data,
  output logic             o_reg_write,
  output logic [4:0]       o_rd
);

  assign o_reg_write = i_reg_write;
  assign o_rd        = i_rd;

  mux #(.WIDTH(WIDTH), .NUM_INPUTS(4)) u_wb_mux (
    .i_d  ({i_pc_imm, i_pc_plus4, i_load_data, i_alu_result}),
    .i_sel(i_wb_sel),
    .o_y  (o_wb_data)
  );

endmodule
