// =============================================================================
// branch_check.sv  (Level 4, New - Section 4.5.9)
// Misprediction detector in ID:
// o_redirect = i_valid & ( (actual ^ pred)
//                        | (actual & pred & (pred_target != br_target)) )
// i_valid = ~stall & ~exe_redirect.
// =============================================================================
`timescale 1ns/1ps
module branch_check #(
  parameter int WIDTH = 32
) (
  input  logic             i_valid,
  input  logic             i_actual_taken,
  input  logic             i_pred_taken,
  input  logic [WIDTH-1:0] i_pred_target,
  input  logic [WIDTH-1:0] i_br_target,
  output logic             o_redirect
);

  assign o_redirect = i_valid &
                      ( (i_actual_taken ^ i_pred_taken) |
                        (i_actual_taken & i_pred_taken & (i_pred_target != i_br_target)) );

endmodule
