// =============================================================================
// forwarding_unit.sv  (Level 2 - Section 11)
// EXE forwarding (11.3): 10 = EX/MEM, 01 = MEM/WB, 00 = ID/EX; EX/MEM wins.
// Branch-comparator forwarding in ID from EX/MEM (11.5). x0 never forwarded.
// =============================================================================
`timescale 1ns/1ps
module forwarding_unit
  import riscv_pkg::*;
(
  input  logic [4:0] i_rs1_ex,
  input  logic [4:0] i_rs2_ex,
  input  logic [4:0] i_rs1_id,
  input  logic [4:0] i_rs2_id,
  input  logic [4:0] i_rd_mem,
  input  logic       i_reg_write_mem,
  input  logic [4:0] i_rd_wb,
  input  logic       i_reg_write_wb,
  output logic [1:0] o_fwd_a,
  output logic [1:0] o_fwd_b,
  output logic       o_fwd_br_a,
  output logic       o_fwd_br_b
);

  logic ex_a, wb_a, ex_b, wb_b;

  assign ex_a = i_reg_write_mem & (i_rd_mem != 5'd0) & (i_rd_mem == i_rs1_ex);
  assign wb_a = i_reg_write_wb  & (i_rd_wb  != 5'd0) & (i_rd_wb  == i_rs1_ex);
  assign ex_b = i_reg_write_mem & (i_rd_mem != 5'd0) & (i_rd_mem == i_rs2_ex);
  assign wb_b = i_reg_write_wb  & (i_rd_wb  != 5'd0) & (i_rd_wb  == i_rs2_ex);

  assign o_fwd_a = ex_a ? FWD_MEM : (wb_a ? FWD_WB : FWD_RF);
  assign o_fwd_b = ex_b ? FWD_MEM : (wb_b ? FWD_WB : FWD_RF);

  assign o_fwd_br_a = i_reg_write_mem & (i_rd_mem != 5'd0) & (i_rd_mem == i_rs1_id);
  assign o_fwd_br_b = i_reg_write_mem & (i_rd_mem != 5'd0) & (i_rd_mem == i_rs2_id);

endmodule
