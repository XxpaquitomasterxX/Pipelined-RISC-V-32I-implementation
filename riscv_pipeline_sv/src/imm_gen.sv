// =============================================================================
// imm_gen.sv  (Level 4, Reused from v0.7 - Section 4.4.5 of v0.7)
// Builds the sign-extended immediate selected by i_imm_sel.
// 000 I, 001 S, 010 B, 011 U, 100 J, others 0. Sign bit is always instr[31].
// =============================================================================
`timescale 1ns/1ps
module imm_gen
  import riscv_pkg::*;
#(
  parameter int WIDTH = 32
) (
  input  logic [WIDTH-1:0] i_instr,
  input  logic [2:0]       i_imm_sel,
  output logic [WIDTH-1:0] o_imm
);

  logic [31:0] imm32;

  always_comb begin
    case (i_imm_sel)
      IMM_I:   imm32 = {{20{i_instr[31]}}, i_instr[31:20]};
      IMM_S:   imm32 = {{20{i_instr[31]}}, i_instr[31:25], i_instr[11:7]};
      IMM_B:   imm32 = {{19{i_instr[31]}}, i_instr[31], i_instr[7], i_instr[30:25],
                        i_instr[11:8], 1'b0};
      IMM_U:   imm32 = {i_instr[31:12], 12'b0};
      IMM_J:   imm32 = {{11{i_instr[31]}}, i_instr[31], i_instr[19:12], i_instr[20],
                        i_instr[30:21], 1'b0};
      default: imm32 = 32'b0;
    endcase
  end

  // Sign-extend (or truncate) the 32-bit RV32I immediate to WIDTH bits
  assign o_imm = WIDTH'($signed(imm32));

endmodule
