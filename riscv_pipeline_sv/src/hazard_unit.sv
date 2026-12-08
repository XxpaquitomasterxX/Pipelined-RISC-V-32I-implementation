// =============================================================================
// hazard_unit.sv  (Level 2 - Section 10)
// Combinational stall / flush logic: load-use (10.3), branch operand hazards
// in ID (10.4) and the stall / flush outputs (10.5). No register x0 hazards
// (HR-06).
// =============================================================================
`timescale 1ns/1ps
module hazard_unit (
  input  logic [4:0] i_rs1_id,
  input  logic [4:0] i_rs2_id,
  input  logic       i_use_rs1_id,
  input  logic       i_use_rs2_id,
  input  logic       i_branch_id,
  input  logic [4:0] i_rd_ex,
  input  logic       i_reg_write_ex,
  input  logic       i_mem_read_ex,
  input  logic [4:0] i_rd_mem,
  input  logic       i_mem_read_mem,
  input  logic       i_id_redirect,
  input  logic       i_exe_redirect,
  output logic       o_stall,
  output logic       o_pc_en,
  output logic       o_if_id_en,
  output logic       o_if_id_clr,
  output logic       o_id_ex_clr
);

  logic load_use, branch_ex, branch_mem;

  assign load_use   = i_mem_read_ex & (i_rd_ex != 5'd0) &
                      ( (i_use_rs1_id & (i_rd_ex == i_rs1_id)) |
                        (i_use_rs2_id & (i_rd_ex == i_rs2_id)) );

  assign branch_ex  = i_branch_id & i_reg_write_ex & (i_rd_ex != 5'd0) &
                      ( (i_rd_ex == i_rs1_id) | (i_rd_ex == i_rs2_id) );

  assign branch_mem = i_branch_id & i_mem_read_mem & (i_rd_mem != 5'd0) &
                      ( (i_rd_mem == i_rs1_id) | (i_rd_mem == i_rs2_id) );

  assign o_stall     = load_use | branch_ex | branch_mem;
  assign o_pc_en     = ~o_stall | i_exe_redirect;     // a redirect always loads the PC
  assign o_if_id_en  = ~o_stall;
  assign o_if_id_clr = i_exe_redirect | i_id_redirect; // flush wins over stall
  assign o_id_ex_clr = o_stall | i_exe_redirect;       // bubble or flush

endmodule
