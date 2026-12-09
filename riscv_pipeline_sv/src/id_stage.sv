// =============================================================================
// id_stage.sv  (Level 2 - Sections 4.2.2, 4.4.2)
// Decode, register file read (with WB bypass), immediate generation, control
// generation and conditional-branch resolution (D-01): operand forwarding
// muxes, branch_cmp, branch target adder, jump_branch_decoder (branches only),
// redirect-PC mux and branch_check. Produces the predictor update.
// =============================================================================
`timescale 1ns/1ps
module id_stage
  import riscv_pkg::*;
#(
  parameter int WIDTH = 32
) (
  input  logic             i_clk,
  input  logic             i_rst_n,
  input  logic [31:0]      i_instr,
  input  logic [WIDTH-1:0] i_pc,
  input  logic [WIDTH-1:0] i_pc_plus4,
  input  logic             i_pred_taken,
  input  logic [WIDTH-1:0] i_pred_target,
  input  logic             i_wb_reg_write,
  input  logic [4:0]       i_wb_rd,
  input  logic [WIDTH-1:0] i_wb_data,
  input  logic             i_fwd_br_a,
  input  logic             i_fwd_br_b,
  input  logic [WIDTH-1:0] i_mem_fwd_data,
  input  logic             i_stall,
  input  logic             i_exe_redirect,
  // to ID/EX
  output logic             o_reg_write,
  output logic             o_mem_write,
  output logic             o_mem_read,
  output logic [1:0]       o_wb_sel,
  output logic [3:0]       o_alu_ctrl,
  output logic             o_alu_src_b,
  output logic             o_jal,
  output logic             o_jalr,
  output logic [2:0]       o_funct3,
  output logic [WIDTH-1:0] o_rs1_data,
  output logic [WIDTH-1:0] o_rs2_data,
  output logic [WIDTH-1:0] o_imm,
  output logic [4:0]       o_rs1,
  output logic [4:0]       o_rs2,
  output logic             o_use_rs1,
  output logic             o_use_rs2,
  output logic [4:0]       o_rd,
  output logic [WIDTH-1:0] o_pc,
  output logic [WIDTH-1:0] o_pc_plus4,
  // branch resolution
  output logic             o_branch,
  output logic             o_id_redirect,
  output logic [WIDTH-1:0] o_id_redirect_pc,
  output logic             o_bp_update,
  output logic [WIDTH-1:0] o_bp_pc,
  output logic             o_bp_taken,
  output logic [WIDTH-1:0] o_bp_target
);

  // Instruction fields (Section 4.4.2)
  logic [6:0] opcode;
  logic [6:0] funct7;
  assign opcode   = i_instr[6:0];
  assign o_rd     = i_instr[11:7];
  assign o_funct3 = i_instr[14:12];
  assign o_rs1    = i_instr[19:15];
  assign o_rs2    = i_instr[24:20];
  assign funct7   = i_instr[31:25];

  assign o_pc       = i_pc;
  assign o_pc_plus4 = i_pc_plus4;

  logic [2:0]       imm_sel;
  logic             rs_rd_unused;   // OI-P12: read enable tied to 1 instead
  logic [WIDTH-1:0] br_op_a, br_op_b;
  logic             br_eq, br_lt, br_ltu;
  logic             br_taken;
  logic             br_clr_unused;
  logic [WIDTH-1:0] br_target;
  logic             resolve_valid;

  // ---------------------------------------------------------------- decoders
  main_decoder u_main_decoder (
    .i_opcode   (opcode),
    .i_funct3   (o_funct3),
    .i_funct7   (funct7),
    .o_reg_write(o_reg_write),
    .o_rs_rd    (rs_rd_unused),
    .o_use_rs1  (o_use_rs1),
    .o_use_rs2  (o_use_rs2),
    .o_imm_sel  (imm_sel),
    .o_mem_write(o_mem_write),
    .o_mem_read (o_mem_read),
    .o_wb_sel   (o_wb_sel),
    .o_branch   (o_branch),
    .o_jal      (o_jal),
    .o_jalr     (o_jalr)
  );

  alu_decoder u_alu_decoder (
    .i_opcode   (opcode),
    .i_funct3   (o_funct3),
    .i_funct7   (funct7),
    .o_alu_ctrl (o_alu_ctrl),
    .o_alu_src_b(o_alu_src_b)
  );

  // ----------------------------------------------------------- register file
  regfile #(.WIDTH(WIDTH), .N(32), .SIZE(5)) u_regfile (
    .i_clk   (i_clk),
    .i_rst_n (i_rst_n),
    .i_rs1   (o_rs1),
    .i_rs2   (o_rs2),
    .i_rd    (i_wb_rd),
    .i_rs_rd (1'b1),
    .i_rd_wr (i_wb_reg_write),
    .i_w_data(i_wb_data),
    .o_rdata1(o_rs1_data),
    .o_rdata2(o_rs2_data)
  );

  imm_gen #(.WIDTH(WIDTH)) u_imm_gen (
    .i_instr  (i_instr),
    .i_imm_sel(imm_sel),
    .o_imm    (o_imm)
  );

  // ------------------------------------------------------- branch resolution
  // Operand muxes: 0 = register file, 1 = EX/MEM forwarded value
  mux #(.WIDTH(WIDTH), .NUM_INPUTS(2)) u_br_a_mux (
    .i_d({i_mem_fwd_data, o_rs1_data}), .i_sel(i_fwd_br_a), .o_y(br_op_a)
  );
  mux #(.WIDTH(WIDTH), .NUM_INPUTS(2)) u_br_b_mux (
    .i_d({i_mem_fwd_data, o_rs2_data}), .i_sel(i_fwd_br_b), .o_y(br_op_b)
  );

  branch_cmp #(.WIDTH(WIDTH)) u_branch_cmp (
    .i_a(br_op_a), .i_b(br_op_b), .o_eq(br_eq), .o_lt(br_lt), .o_ltu(br_ltu)
  );

  jump_branch_decoder u_br_decoder (
    .i_branch (o_branch),
    .i_jal    (1'b0),
    .i_jalr   (1'b0),
    .i_funct3 (o_funct3),
    .i_alu_eq (br_eq),
    .i_alu_lt (br_lt),
    .i_alu_ltu(br_ltu),
    .o_pc_sel (br_taken),
    .o_clr    (br_clr_unused)
  );

  adder #(.WIDTH(WIDTH)) u_br_target_adder (
    .i_a(i_pc), .i_b(o_imm), .o_sum(br_target)
  );

  // id_redirect_pc = br_taken ? br_target : pc_plus4
  mux #(.WIDTH(WIDTH), .NUM_INPUTS(2)) u_redirect_mux (
    .i_d({br_target, i_pc_plus4}), .i_sel(br_taken), .o_y(o_id_redirect_pc)
  );

  assign resolve_valid = ~i_stall & ~i_exe_redirect;

  branch_check #(.WIDTH(WIDTH)) u_branch_check (
    .i_valid       (resolve_valid),
    .i_actual_taken(br_taken),
    .i_pred_taken  (i_pred_taken),
    .i_pred_target (i_pred_target),
    .i_br_target   (br_target),
    .o_redirect    (o_id_redirect)
  );

  // Predictor update (Section 4.4.2, 12.7)
  assign o_bp_update = o_branch & resolve_valid;
  assign o_bp_pc     = i_pc;
  assign o_bp_taken  = br_taken;
  assign o_bp_target = br_target;

endmodule
