// =============================================================================
// branch_check_tb.sv - testbench for branch_check (Section 4.5.9, Table 12.5)
// =============================================================================
`timescale 1ns/1ps
module branch_check_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;
  logic        valid, actual, pred, redirect;
  logic [31:0] pred_target, br_target;

  branch_check dut_branch_check (
    .i_valid(valid), .i_actual_taken(actual), .i_pred_taken(pred),
    .i_pred_target(pred_target), .i_br_target(br_target), .o_redirect(redirect)
  );

  task automatic t(input string name, input logic v, input logic act, input logic pr,
                   input logic [31:0] pt, input logic [31:0] bt, input logic exp);
    valid = v; actual = act; pred = pr; pred_target = pt; br_target = bt; #1;
    error_count += check(name, redirect, exp);
  endtask

  task automatic run_tests();
    // Table 12.5 cases (valid = 1)
    t("pred NT, actual NT -> none",               1, 0, 0, 32'h0,   32'h100, 0);
    t("pred NT, actual T  -> redirect",           1, 1, 0, 32'h0,   32'h100, 1);
    t("pred T,  actual T same target -> none",    1, 1, 1, 32'h100, 32'h100, 0);
    t("pred T,  actual T diff target -> redirect",1, 1, 1, 32'h104, 32'h100, 1);
    t("pred T,  actual NT -> redirect",           1, 0, 1, 32'h100, 32'h100, 1);
    t("non-branch with BTB hit -> redirect",      1, 0, 1, 32'h200, 32'h0,   1);
    // Resolution not allowed (stall or EXE redirect): never redirect
    t("valid=0 pred NT actual T",                 0, 1, 0, 32'h0,   32'h100, 0);
    t("valid=0 pred T actual NT",                 0, 0, 1, 32'h100, 32'h100, 0);
    t("valid=0 diff target",                      0, 1, 1, 32'h104, 32'h100, 0);
    report("branch_check_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
