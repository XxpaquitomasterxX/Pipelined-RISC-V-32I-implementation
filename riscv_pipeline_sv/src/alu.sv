// =============================================================================
// alu.sv  (Level 4, Reused from v0.7 - Section 4.4.6 of v0.7, Table 5.4)
// Combinational ALU. Shift amount is i_b[$clog2(WIDTH)-1:0] (i_b[4:0] for 32).
// The flags are computed from the operands, independent of i_alu_ctrl; in the
// pipeline they are left unconnected (OI-P13).
// =============================================================================
`timescale 1ns/1ps
module alu
  import riscv_pkg::*;
#(
  parameter int WIDTH = 32
) (
  input  logic [WIDTH-1:0] i_a,
  input  logic [WIDTH-1:0] i_b,
  input  logic [3:0]       i_alu_ctrl,
  output logic [WIDTH-1:0] o_result,
  output logic             o_alu_eq,
  output logic             o_alu_lt,
  output logic             o_alu_ltu
);

  localparam int SHAMT_W = $clog2(WIDTH);
  logic [SHAMT_W-1:0] shamt;

  assign shamt     = i_b[SHAMT_W-1:0];
  assign o_alu_eq  = (i_a == i_b);
  assign o_alu_lt  = ($signed(i_a) < $signed(i_b));
  assign o_alu_ltu = (i_a < i_b);

  always_comb begin
    case (i_alu_ctrl)
      ALU_ADD:    o_result = i_a + i_b;
      ALU_SUB:    o_result = i_a - i_b;
      ALU_SLL:    o_result = i_a << shamt;
      ALU_SLT:    o_result = {{(WIDTH-1){1'b0}}, o_alu_lt};
      ALU_SLTU:   o_result = {{(WIDTH-1){1'b0}}, o_alu_ltu};
      ALU_XOR:    o_result = i_a ^ i_b;
      ALU_SRL:    o_result = i_a >> shamt;
      ALU_SRA:    o_result = WIDTH'($signed(i_a) >>> shamt);
      ALU_OR:     o_result = i_a | i_b;
      ALU_AND:    o_result = i_a & i_b;
      ALU_PASS_B: o_result = i_b;
      default:    o_result = i_a + i_b;   // others -> ADD
    endcase
  end

endmodule
