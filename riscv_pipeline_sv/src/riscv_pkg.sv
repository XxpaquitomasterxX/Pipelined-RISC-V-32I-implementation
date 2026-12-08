// =============================================================================
// riscv_pkg.sv
// Shared constants for the RV32I five-stage pipelined core (SR-16).
// Spec: RISC-V RV32I Pipelined Microcontroller, Architecture Specification v1.0
// =============================================================================
`timescale 1ns/1ps
package riscv_pkg;

  // ---------------------------------------------------------------------------
  // Opcodes (Appendix B, Table 5.2)
  // ---------------------------------------------------------------------------
  localparam logic [6:0] OPC_OP      = 7'b0110011;  // R-type
  localparam logic [6:0] OPC_OP_IMM  = 7'b0010011;  // I-type ALU
  localparam logic [6:0] OPC_LOAD    = 7'b0000011;
  localparam logic [6:0] OPC_STORE   = 7'b0100011;
  localparam logic [6:0] OPC_BRANCH  = 7'b1100011;
  localparam logic [6:0] OPC_JAL     = 7'b1101111;
  localparam logic [6:0] OPC_JALR    = 7'b1100111;
  localparam logic [6:0] OPC_LUI     = 7'b0110111;
  localparam logic [6:0] OPC_AUIPC   = 7'b0010111;
  localparam logic [6:0] OPC_FENCE   = 7'b0001111;  // decoded as NOP
  localparam logic [6:0] OPC_SYSTEM  = 7'b1110011;  // decoded as NOP

  // funct7 values
  localparam logic [6:0] F7_ZERO     = 7'b0000000;
  localparam logic [6:0] F7_ALT      = 7'b0100000;  // SUB / SRA / SRAI

  // ---------------------------------------------------------------------------
  // ALU control encoding (Table 5.4)
  // ---------------------------------------------------------------------------
  localparam logic [3:0] ALU_ADD    = 4'b0000;
  localparam logic [3:0] ALU_SUB    = 4'b0001;
  localparam logic [3:0] ALU_SLL    = 4'b0010;
  localparam logic [3:0] ALU_SLT    = 4'b0011;
  localparam logic [3:0] ALU_SLTU   = 4'b0100;
  localparam logic [3:0] ALU_XOR    = 4'b0101;
  localparam logic [3:0] ALU_SRL    = 4'b0110;
  localparam logic [3:0] ALU_SRA    = 4'b0111;
  localparam logic [3:0] ALU_OR     = 4'b1000;
  localparam logic [3:0] ALU_AND    = 4'b1001;
  localparam logic [3:0] ALU_PASS_B = 4'b1010;

  // ---------------------------------------------------------------------------
  // Immediate select (Table 5.1)
  // ---------------------------------------------------------------------------
  localparam logic [2:0] IMM_I = 3'b000;
  localparam logic [2:0] IMM_S = 3'b001;
  localparam logic [2:0] IMM_B = 3'b010;
  localparam logic [2:0] IMM_U = 3'b011;
  localparam logic [2:0] IMM_J = 3'b100;

  // ---------------------------------------------------------------------------
  // Write-back select (Table 5.1, D-05)
  // ---------------------------------------------------------------------------
  localparam logic [1:0] WB_ALU    = 2'b00;
  localparam logic [1:0] WB_LOAD   = 2'b01;
  localparam logic [1:0] WB_PC4    = 2'b10;
  localparam logic [1:0] WB_PC_IMM = 2'b11;

  // ---------------------------------------------------------------------------
  // Memory access mode (Table 8.2)
  // ---------------------------------------------------------------------------
  localparam logic [1:0] MODE_BYTE = 2'b00;
  localparam logic [1:0] MODE_HALF = 2'b01;
  localparam logic [1:0] MODE_WORD = 2'b10;
  localparam logic [1:0] MODE_NONE = 2'b11;  // not allowed: ignored

  // ---------------------------------------------------------------------------
  // Forwarding mux selects (Table 11.2)
  // ---------------------------------------------------------------------------
  localparam logic [1:0] FWD_RF  = 2'b00;  // value read in ID (ID/EX)
  localparam logic [1:0] FWD_WB  = 2'b01;  // MEM/WB (wb_data)
  localparam logic [1:0] FWD_MEM = 2'b10;  // EX/MEM (mem_fwd_data)

  // ---------------------------------------------------------------------------
  // Next-PC mux selects (Table 4.9)
  // ---------------------------------------------------------------------------
  localparam logic [1:0] NPC_PC4  = 2'b00;
  localparam logic [1:0] NPC_PRED = 2'b01;
  localparam logic [1:0] NPC_ID   = 2'b10;
  localparam logic [1:0] NPC_EXE  = 2'b11;

  // ---------------------------------------------------------------------------
  // NOP encoding: addi x0, x0, 0 (Table 1.1)
  // ---------------------------------------------------------------------------
  localparam logic [31:0] NOP_INSTR = 32'h0000_0013;

  // ---------------------------------------------------------------------------
  // Encoding validation (Table 5.3). Shared by main_decoder and alu_decoder so
  // both decoders agree on which encodings are executed as NOP (FR-04).
  // ---------------------------------------------------------------------------
  function automatic logic is_valid_instr(input logic [6:0] opcode,
                                          input logic [2:0] funct3,
                                          input logic [6:0] funct7);
    logic valid;
    case (opcode)
      OPC_OP:     valid = (funct7 == F7_ZERO) ||
                          ((funct7 == F7_ALT) && ((funct3 == 3'b000) || (funct3 == 3'b101)));
      OPC_OP_IMM: begin
                    if (funct3 == 3'b001)      valid = (funct7 == F7_ZERO);
                    else if (funct3 == 3'b101) valid = (funct7 == F7_ZERO) || (funct7 == F7_ALT);
                    else                       valid = 1'b1;
                  end
      OPC_LOAD:   valid = (funct3 == 3'b000) || (funct3 == 3'b001) || (funct3 == 3'b010) ||
                          (funct3 == 3'b100) || (funct3 == 3'b101);
      OPC_STORE:  valid = (funct3 == 3'b000) || (funct3 == 3'b001) || (funct3 == 3'b010);
      OPC_BRANCH: valid = (funct3 != 3'b010) && (funct3 != 3'b011);
      OPC_JALR:   valid = (funct3 == 3'b000);
      OPC_JAL,
      OPC_LUI,
      OPC_AUIPC:  valid = 1'b1;
      default:    valid = 1'b0;   // FENCE, SYSTEM and undefined opcodes
    endcase
    return valid;
  endfunction

endpackage
