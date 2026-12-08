// =============================================================================
// jump_branch_decoder.sv  (Level 4, Reused from v0.7 - Section 4.5.7)
// cond     = flag(funct3[2:1]) ^ funct3[0]   (eq: 00, lt: 10, ltu: 11)
// o_pc_sel = i_jal | i_jalr | (i_branch & cond)
// o_clr    = i_jalr                          (lsb_clear enable)
// funct3 = 010 / 011 are undefined branches: cond = 0 (v0.7 Table 4.15).
// Two instances: ID (branches, br_taken) and EXE (jumps, exe_redirect).
// =============================================================================
`timescale 1ns/1ps
module jump_branch_decoder (
  input  logic       i_branch,
  input  logic       i_jal,
  input  logic       i_jalr,
  input  logic [2:0] i_funct3,
  input  logic       i_alu_eq,
  input  logic       i_alu_lt,
  input  logic       i_alu_ltu,
  output logic       o_pc_sel,
  output logic       o_clr
);

  logic cond;

  always_comb begin
    case (i_funct3[2:1])
      2'b00:   cond = i_alu_eq  ^ i_funct3[0];   // BEQ / BNE
      2'b10:   cond = i_alu_lt  ^ i_funct3[0];   // BLT / BGE
      2'b11:   cond = i_alu_ltu ^ i_funct3[0];   // BLTU / BGEU
      default: cond = 1'b0;                      // 010, 011 undefined
    endcase
  end

  assign o_pc_sel = i_jal | i_jalr | (i_branch & cond);
  assign o_clr    = i_jalr;

endmodule
