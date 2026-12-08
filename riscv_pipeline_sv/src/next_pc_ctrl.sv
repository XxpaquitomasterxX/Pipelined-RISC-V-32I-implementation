// =============================================================================
// next_pc_ctrl.sv  (Level 4, New - Section 4.5.8)
// Priority encoder for the next-PC mux (PR-04):
// EXE redirect (11) > ID redirect (10) > prediction (01) > PC+4 (00).
// =============================================================================
`timescale 1ns/1ps
module next_pc_ctrl
  import riscv_pkg::*;
(
  input  logic       i_exe_redirect,
  input  logic       i_id_redirect,
  input  logic       i_pred_taken,
  output logic [1:0] o_npc_sel
);

  always_comb begin
    if (i_exe_redirect)     o_npc_sel = NPC_EXE;
    else if (i_id_redirect) o_npc_sel = NPC_ID;
    else if (i_pred_taken)  o_npc_sel = NPC_PRED;
    else                    o_npc_sel = NPC_PC4;
  end

endmodule
