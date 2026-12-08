// =============================================================================
// mem_stage.sv  (Level 2 - Sections 4.2.4, 4.4.4)
// Data memory, byte_selector, load_ext and the forward-data 4:1 mux
// (select wb_sel: d0 alu_result, d1 alu_result, d2 pc_plus4, d3 pc_imm).
// =============================================================================
`timescale 1ns/1ps
module mem_stage #(
  parameter int WIDTH  = 32,
  parameter int ADDR_W = 12
) (
  input  logic             i_clk,
  input  logic             i_reg_write,
  input  logic             i_mem_write,
  input  logic             i_mem_read,
  input  logic [1:0]       i_wb_sel,
  input  logic [2:0]       i_funct3,
  input  logic [WIDTH-1:0] i_alu_result,
  input  logic [WIDTH-1:0] i_store_data,
  input  logic [WIDTH-1:0] i_pc_plus4,
  input  logic [WIDTH-1:0] i_pc_imm,
  input  logic [4:0]       i_rd,
  output logic [WIDTH-1:0] o_load_data,
  output logic [WIDTH-1:0] o_mem_fwd_data,
  output logic             o_reg_write,
  output logic [1:0]       o_wb_sel,
  output logic [WIDTH-1:0] o_alu_result,
  output logic [WIDTH-1:0] o_pc_plus4,
  output logic [WIDTH-1:0] o_pc_imm,
  output logic [4:0]       o_rd
);

  logic [1:0]  mode;
  logic [31:0] rdata;

  // pass-through (i_mem_read is only used by the hazard unit, OI-P09)
  assign o_reg_write  = i_reg_write;
  assign o_wb_sel     = i_wb_sel;
  assign o_alu_result = i_alu_result;
  assign o_pc_plus4   = i_pc_plus4;
  assign o_pc_imm     = i_pc_imm;
  assign o_rd         = i_rd;

  byte_selector u_byte_selector (
    .i_funct3(i_funct3),
    .o_mode  (mode)
  );

  mem #(.ADDR_W(ADDR_W), .DEPTH(2 ** ADDR_W)) u_dmem (
    .i_clk  (i_clk),
    .i_addr (i_alu_result[ADDR_W-1:0]),
    .i_wr   (i_mem_write),
    .i_rd   (1'b1),
    .i_mode (mode),
    .i_wdata(i_store_data[31:0]),
    .o_rdata(rdata)
  );

  load_ext #(.WIDTH(WIDTH)) u_load_ext (
    .i_rdata    (WIDTH'(rdata)),
    .i_funct3   (i_funct3),
    .o_load_data(o_load_data)
  );

  // Value this instruction will write back (load: alu_result, never consumed)
  mux #(.WIDTH(WIDTH), .NUM_INPUTS(4)) u_fwd_data_mux (
    .i_d  ({i_pc_imm, i_pc_plus4, i_alu_result, i_alu_result}),
    .i_sel(i_wb_sel),
    .o_y  (o_mem_fwd_data)
  );

endmodule
