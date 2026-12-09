// =============================================================================
// alu_decoder.sv  (Level 4, Reused from v0.7 - Section 5.4, Table 5.5)
// Produces the ALU operation (o_alu_ctrl) and operand-B select
// (o_alu_src_b: 0 = rs2, 1 = immediate). Invalid encodings -> ADD, src_b 0.
// =============================================================================
`timescale 1ns/1ps
module alu_decoder
  import riscv_pkg::*;
(
  input  logic [6:0] i_opcode,
  input  logic [2:0] i_funct3,
  input  logic [6:0] i_funct7,
  output logic [3:0] o_alu_ctrl,
  output logic       o_alu_src_b
);

  // funct3 -> ALU operation shared by OP and OP-IMM
  function automatic logic [3:0] funct3_op(input logic [2:0] f3, input logic alt);
    case (f3)
      3'b000:  return alt ? ALU_SUB : ALU_ADD;
      3'b001:  return ALU_SLL;
      3'b010:  return ALU_SLT;
      3'b011:  return ALU_SLTU;
      3'b100:  return ALU_XOR;
      3'b101:  return alt ? ALU_SRA : ALU_SRL;
      3'b110:  return ALU_OR;
      default: return ALU_AND;   // 3'b111
    endcase
  endfunction

  always_comb begin
    o_alu_ctrl  = ALU_ADD;
    o_alu_src_b = 1'b0;

    if (is_valid_instr(i_opcode, i_funct3, i_funct7)) begin
      case (i_opcode)
        OPC_OP: begin
          o_alu_ctrl  = funct3_op(i_funct3, i_funct7 == F7_ALT);
          o_alu_src_b = 1'b0;
        end
        OPC_OP_IMM: begin
          // ADDI has no SUBI: funct7 only matters for funct3 = 101 (SRLI/SRAI)
          o_alu_ctrl  = funct3_op(i_funct3, (i_funct3 == 3'b101) && (i_funct7 == F7_ALT));
          o_alu_src_b = 1'b1;
        end
        OPC_LOAD, OPC_STORE: begin
          o_alu_ctrl  = ALU_ADD;      // address = rs1 + imm
          o_alu_src_b = 1'b1;
        end
        OPC_BRANCH: begin
          o_alu_ctrl  = ALU_SUB;      // result unused (branches resolved in ID)
          o_alu_src_b = 1'b0;
        end
        OPC_LUI: begin
          o_alu_ctrl  = ALU_PASS_B;
          o_alu_src_b = 1'b1;
        end
        default: begin                // AUIPC, JAL, JALR: result unused
          o_alu_ctrl  = ALU_ADD;
          o_alu_src_b = 1'b0;
        end
      endcase
    end
  end

endmodule
