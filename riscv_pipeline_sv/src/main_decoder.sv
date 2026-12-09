// =============================================================================
// main_decoder.sv  (Level 4, Modified - Sections 4.5.4, 5.2, 5.3)
// Combinational main decoder. Adds o_mem_read, o_use_rs1 and o_use_rs2 to the
// v0.7 decoder. Encodings that fail Table 5.3, and any opcode not listed
// (FENCE, PAUSE, ECALL, EBREAK, undefined), produce the NOP row (all 0).
// Don't-care outputs are driven 0.
// =============================================================================
`timescale 1ns/1ps
module main_decoder
  import riscv_pkg::*;
(
  input  logic [6:0] i_opcode,
  input  logic [2:0] i_funct3,
  input  logic [6:0] i_funct7,
  output logic       o_reg_write,
  output logic       o_rs_rd,      // not connected in id_stage (OI-P12)
  output logic       o_use_rs1,
  output logic       o_use_rs2,
  output logic [2:0] o_imm_sel,
  output logic       o_mem_write,
  output logic       o_mem_read,
  output logic [1:0] o_wb_sel,
  output logic       o_branch,
  output logic       o_jal,
  output logic       o_jalr
);

  always_comb begin
    // NOP row (default)
    o_reg_write = 1'b0;
    o_rs_rd     = 1'b0;
    o_use_rs1   = 1'b0;
    o_use_rs2   = 1'b0;
    o_imm_sel   = IMM_I;
    o_mem_write = 1'b0;
    o_mem_read  = 1'b0;
    o_wb_sel    = WB_ALU;
    o_branch    = 1'b0;
    o_jal       = 1'b0;
    o_jalr      = 1'b0;

    if (is_valid_instr(i_opcode, i_funct3, i_funct7)) begin
      case (i_opcode)
        OPC_OP: begin
          o_reg_write = 1'b1; o_rs_rd = 1'b1; o_use_rs1 = 1'b1; o_use_rs2 = 1'b1;
          o_wb_sel    = WB_ALU;
        end
        OPC_OP_IMM: begin
          o_reg_write = 1'b1; o_rs_rd = 1'b1; o_use_rs1 = 1'b1;
          o_imm_sel   = IMM_I; o_wb_sel = WB_ALU;
        end
        OPC_LOAD: begin
          o_reg_write = 1'b1; o_rs_rd = 1'b1; o_use_rs1 = 1'b1;
          o_imm_sel   = IMM_I; o_mem_read = 1'b1; o_wb_sel = WB_LOAD;
        end
        OPC_STORE: begin
          o_rs_rd     = 1'b1; o_use_rs1 = 1'b1; o_use_rs2 = 1'b1;
          o_imm_sel   = IMM_S; o_mem_write = 1'b1;
        end
        OPC_BRANCH: begin
          o_rs_rd     = 1'b1; o_use_rs1 = 1'b1; o_use_rs2 = 1'b1;
          o_imm_sel   = IMM_B; o_branch = 1'b1;
        end
        OPC_JAL: begin
          o_reg_write = 1'b1; o_imm_sel = IMM_J; o_wb_sel = WB_PC4; o_jal = 1'b1;
        end
        OPC_JALR: begin
          o_reg_write = 1'b1; o_rs_rd = 1'b1; o_use_rs1 = 1'b1;
          o_imm_sel   = IMM_I; o_wb_sel = WB_PC4; o_jalr = 1'b1;
        end
        OPC_LUI: begin
          o_reg_write = 1'b1; o_imm_sel = IMM_U; o_wb_sel = WB_ALU;
        end
        OPC_AUIPC: begin
          o_reg_write = 1'b1; o_imm_sel = IMM_U; o_wb_sel = WB_PC_IMM;
        end
        default: ;  // unreachable: is_valid_instr() rejects other opcodes
      endcase
    end
  end

endmodule
