// =============================================================================
// exe_stage.sv  (Level 2 - Sections 4.2.3, 4.4.3)
// Forwarding muxes (3:1), ALU src-B mux, ALU, target base mux, target adder,
// lsb_clear and a jump_branch_decoder for jumps. JAL/JALR redirect from here.
// =============================================================================
`timescale 1ns/1ps
module exe_stage
  import riscv_pkg::*;
#(
  parameter int WIDTH = 32
) (
  input  logic             i_reg_write,
  input  logic             i_mem_write,
  input  logic             i_mem_read,
  input  logic [1:0]       i_wb_sel,
  input  logic [3:0]       i_alu_ctrl,
  input  logic             i_alu_src_b,
  input  logic             i_jal,
  input  logic             i_jalr,
  input  logic [2:0]       i_funct3,
  input  logic [WIDTH-1:0] i_rs1_data,
  input  logic [WIDTH-1:0] i_rs2_data,
  input  logic [WIDTH-1:0] i_imm,
  input  logic [WIDTH-1:0] i_pc,
  input  logic [WIDTH-1:0] i_pc_plus4,
  input  logic [4:0]       i_rd,
  input  logic [1:0]       i_fwd_a,
  input  logic [1:0]       i_fwd_b,
  input  logic [WIDTH-1:0] i_mem_fwd_data,
  input  logic [WIDTH-1:0] i_wb_data,
  output logic [WIDTH-1:0] o_alu_result,
  output logic [WIDTH-1:0] o_store_data,
  output logic [WIDTH-1:0] o_pc_imm,
  output logic             o_reg_write,
  output logic             o_mem_write,
  output logic             o_mem_read,
  output logic [1:0]       o_wb_sel,
  output logic [2:0]       o_funct3,
  output logic [WIDTH-1:0] o_pc_plus4,
  output logic [4:0]       o_rd,
  output logic             o_exe_redirect,
  output logic [WIDTH-1:0] o_exe_target
);

  logic [WIDTH-1:0] op_a, op_b, rs2_fwd, target_base;
  logic             lsb_clr;
  logic             alu_eq_nc, alu_lt_nc, alu_ltu_nc;   // OI-P13: unconnected

  // pass-through
  assign o_reg_write = i_reg_write;
  assign o_mem_write = i_mem_write;
  assign o_mem_read  = i_mem_read;
  assign o_wb_sel    = i_wb_sel;
  assign o_funct3    = i_funct3;
  assign o_pc_plus4  = i_pc_plus4;
  assign o_rd        = i_rd;

  // Forwarding muxes: d0 ID/EX, d1 MEM/WB, d2 EX/MEM (code 11 -> d0)
  mux #(.WIDTH(WIDTH), .NUM_INPUTS(3)) u_fwd_a_mux (
    .i_d({i_mem_fwd_data, i_wb_data, i_rs1_data}), .i_sel(i_fwd_a), .o_y(op_a)
  );
  mux #(.WIDTH(WIDTH), .NUM_INPUTS(3)) u_fwd_b_mux (
    .i_d({i_mem_fwd_data, i_wb_data, i_rs2_data}), .i_sel(i_fwd_b), .o_y(rs2_fwd)
  );
  assign o_store_data = rs2_fwd;

  // ALU src-B: 0 rs2, 1 imm
  mux #(.WIDTH(WIDTH), .NUM_INPUTS(2)) u_alu_src_b_mux (
    .i_d({i_imm, rs2_fwd}), .i_sel(i_alu_src_b), .o_y(op_b)
  );

  alu #(.WIDTH(WIDTH)) u_alu (
    .i_a       (op_a),
    .i_b       (op_b),
    .i_alu_ctrl(i_alu_ctrl),
    .o_result  (o_alu_result),
    .o_alu_eq  (alu_eq_nc),
    .o_alu_lt  (alu_lt_nc),
    .o_alu_ltu (alu_ltu_nc)
  );

  // Target base: 0 PC (JAL, AUIPC), 1 forwarded rs1 (JALR)
  mux #(.WIDTH(WIDTH), .NUM_INPUTS(2)) u_target_base_mux (
    .i_d({op_a, i_pc}), .i_sel(i_jalr), .o_y(target_base)
  );

  adder #(.WIDTH(WIDTH)) u_target_adder (
    .i_a(target_base), .i_b(i_imm), .o_sum(o_pc_imm)
  );

  // Jumps only: o_pc_sel = jal | jalr, o_clr = jalr
  jump_branch_decoder u_jump_decoder (
    .i_branch (1'b0),
    .i_jal    (i_jal),
    .i_jalr   (i_jalr),
    .i_funct3 (i_funct3),
    .i_alu_eq (1'b0),
    .i_alu_lt (1'b0),
    .i_alu_ltu(1'b0),
    .o_pc_sel (o_exe_redirect),
    .o_clr    (lsb_clr)
  );

  lsb_clear #(.WIDTH(WIDTH)) u_lsb_clear (
    .i_data(o_pc_imm), .i_clr(lsb_clr), .o_data(o_exe_target)
  );

endmodule
