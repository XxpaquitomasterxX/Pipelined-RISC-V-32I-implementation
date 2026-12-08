// =============================================================================
// btb_tb.sv - testbench for btb (Sections 8.10, 12.3, 12.4; Table 12.4; BR-02)
// Checks: reset invalid (miss), write sets valid/tag/target, hit only with
// matching tag, other entries unaffected, overwrite with new tag/target,
// same-cycle read returns old value, reset clears valid.
// =============================================================================
`timescale 1ns/1ps
module btb_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;

  logic        clk = 1'b0;
  logic        rst_n;
  logic [5:0]  rd_idx, wr_idx;
  logic [3:0]  rd_tag, wr_tag;
  logic        wr_en, hit;
  logic [31:0] wr_target, target;

  always #5 clk = ~clk;

  btb dut_btb (.i_clk(clk), .i_rst_n(rst_n), .i_rd_idx(rd_idx), .i_rd_tag(rd_tag),
               .o_hit(hit), .o_target(target), .i_wr_en(wr_en), .i_wr_idx(wr_idx),
               .i_wr_tag(wr_tag), .i_wr_target(wr_target));

  task automatic write(input int idx, input logic [3:0] tg, input logic [31:0] tgt);
    @(negedge clk); wr_idx = 6'(idx); wr_tag = tg; wr_target = tgt; wr_en = 1;
    @(posedge clk); #1; wr_en = 0;
  endtask

  task automatic lookup(input string name, input int idx, input logic [3:0] tg,
                        input logic exp_hit);
    rd_idx = 6'(idx); rd_tag = tg; #1;
    error_count += check(name, hit, exp_hit);
  endtask

  task automatic run_tests();
    wr_en = 0; wr_idx = 0; wr_tag = 0; wr_target = 0; rd_idx = 0; rd_tag = 0;
    rst_n = 1; #1 rst_n = 0; #2; rst_n = 1;

    for (int k = 0; k < 64; k++) lookup($sformatf("reset entry %0d miss", k), k, 4'h0, 1'b0);
    error_count += check("valid_array all 0 after reset", dut_btb.valid_array, 64'h0);

    write(5, 4'hA, 32'h0000_0A40);
    lookup("hit idx 5 tag A", 5, 4'hA, 1'b1);
    error_count += check("target idx 5", target, 32'h0000_0A40);
    lookup("miss idx 5 tag B (different tag)", 5, 4'hB, 1'b0);
    lookup("miss idx 6 tag A (other entry)",   6, 4'hA, 1'b0);
    error_count += check("tag_array[5]",    dut_btb.tag_array[5],    4'hA);
    error_count += check("target_array[5]", dut_btb.target_array[5], 32'h0000_0A40);

    // same-cycle read returns the old content, then the new one
    @(negedge clk); rd_idx = 5; rd_tag = 4'h3;
    wr_idx = 6'd5; wr_tag = 4'h3; wr_target = 32'h0000_0310; wr_en = 1; #1;
    error_count += check("same-cycle read: old tag -> miss", hit, 1'b0);
    @(posedge clk); #1; wr_en = 0;
    error_count += check("overwrite: new tag hits", hit, 1'b1);
    error_count += check("overwrite: new target",   target, 32'h0000_0310);
    lookup("overwrite: old tag now misses", 5, 4'hA, 1'b0);

    // no write when wr_en = 0
    @(negedge clk); wr_idx = 6'd40; wr_tag = 4'h1; wr_target = 32'h1; wr_en = 0;
    @(posedge clk); #1;
    lookup("no write when wr_en = 0", 40, 4'h1, 1'b0);

    rst_n = 0; #1 rst_n = 1;
    lookup("reset clears valid", 5, 4'h3, 1'b0);
    report("btb_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
