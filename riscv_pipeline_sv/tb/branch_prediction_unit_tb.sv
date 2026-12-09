// =============================================================================
// branch_prediction_unit_tb.sv - testbench for branch_prediction_unit
// (Section 12: 12.2 - 12.7; BR-01, BR-02, BR-03; D-03, D-07; OI-P05;
// BP-01, BP-04, BP-05 at unit level)
// Index = pc[7:2], tag = pc[11:8] for the default sizes.
// =============================================================================
`timescale 1ns/1ps
module branch_prediction_unit_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;

  logic        clk = 1'b0;
  logic        rst_n;
  logic [31:0] pc_if, pred_target, upd_pc, upd_target;
  logic        pred_taken, upd_en, upd_taken;

  always #5 clk = ~clk;

  branch_prediction_unit dut_branch_prediction_unit (
    .i_clk(clk), .i_rst_n(rst_n), .i_pc_if(pc_if),
    .o_pred_taken(pred_taken), .o_pred_target(pred_target),
    .i_upd_en(upd_en), .i_upd_pc(upd_pc), .i_upd_taken(upd_taken), .i_upd_target(upd_target)
  );

  task automatic update(input logic [31:0] p, input logic tk, input logic [31:0] tgt);
    @(negedge clk); upd_pc = p; upd_taken = tk; upd_target = tgt; upd_en = 1;
    @(posedge clk); #1; upd_en = 0;
  endtask

  task automatic predict(input string name, input logic [31:0] p, input logic exp_tk,
                         input logic [31:0] exp_tgt);
    pc_if = p; #1;
    error_count += check({name, ": pred_taken"}, pred_taken, exp_tk);
    if (exp_tk) error_count += check({name, ": pred_target"}, pred_target, exp_tgt);
  endtask

  task automatic run_tests();
    upd_en = 0; upd_pc = 0; upd_taken = 0; upd_target = 0; pc_if = 0;
    rst_n = 1; #1 rst_n = 0; #2; rst_n = 1;

    // BP-01: after reset every branch is predicted not taken
    for (int k = 0; k < 64; k++) predict($sformatf("BP-01 reset pc 0x%0h", k * 4), 32'(k * 4), 0, 0);

    // first taken execution writes BHT and BTB
    update(32'h0000_0040, 1, 32'h0000_0080);
    predict("after taken update", 32'h0000_0040, 1, 32'h0000_0080);
    predict("neighbour pc 0x44 not affected", 32'h0000_0044, 0, 0);
    predict("BP-05 same index, other tag (0x140): BTB miss", 32'h0000_0140, 0, 0);

    // not-taken update: BHT -> 0, BTB entry kept (OI-P05)
    update(32'h0000_0040, 0, 32'h0000_0080);
    predict("after not-taken update", 32'h0000_0040, 0, 0);
    error_count += check("OI-P05 BTB entry stays valid", dut_branch_prediction_unit.u_btb.valid_array[16], 1'b1);
    update(32'h0000_0040, 1, 32'h0000_0080);
    predict("taken again", 32'h0000_0040, 1, 32'h0000_0080);

    // BP-04: never-taken branch does not allocate the BTB
    update(32'h0000_0048, 0, 32'h0000_0100);
    update(32'h0000_0048, 0, 32'h0000_0100);
    error_count += check("BP-04 BTB not allocated (idx 18)", dut_branch_prediction_unit.u_btb.valid_array[18], 1'b0);
    error_count += check("BP-04 BHT idx 18 = 0", dut_branch_prediction_unit.u_bht.bht_array[18], 1'b0);
    predict("BP-04 never-taken branch predicted not taken", 32'h0000_0048, 0, 0);

    // update disabled: no change
    @(negedge clk); upd_pc = 32'h0000_0060; upd_taken = 1; upd_target = 32'h0000_0000; upd_en = 0;
    @(posedge clk); #1;
    predict("upd_en = 0 does not write", 32'h0000_0060, 0, 0);

    // BP-05: second branch with same index replaces the BTB entry
    update(32'h0000_0140, 1, 32'h0000_0200);
    predict("BP-05 0x140 now hits", 32'h0000_0140, 1, 32'h0000_0200);
    predict("BP-05 0x040 now misses (tag)", 32'h0000_0040, 0, 0);
    // shared (untagged) BHT bit: a not-taken 0x040 clears the prediction of 0x140
    update(32'h0000_0040, 0, 32'h0000_0080);
    predict("BHT aliasing: BTB hit but BHT = 0 -> not taken", 32'h0000_0140, 0, 0);

    // last index / largest tag
    update(32'h0000_0FFC, 1, 32'h0000_0004);
    predict("pc 0xFFC (idx 63, tag 0xF)", 32'h0000_0FFC, 1, 32'h0000_0004);
    error_count += check("tag_array[63] = 0xF", dut_branch_prediction_unit.u_btb.tag_array[63], 4'hF);

    // reset clears everything
    rst_n = 0; #1 rst_n = 1;
    predict("reset clears 0xFFC", 32'h0000_0FFC, 0, 0);
    predict("reset clears 0x140", 32'h0000_0140, 0, 0);
    report("branch_prediction_unit_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
