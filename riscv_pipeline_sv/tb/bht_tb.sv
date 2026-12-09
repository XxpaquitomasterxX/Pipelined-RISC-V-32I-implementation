// =============================================================================
// bht_tb.sv - testbench for bht (Sections 8.10, 12.2, 12.4; Table 12.3; BR-01)
// Checks: reset Not Taken, write on rising edge of the selected entry only,
// last-time rule (overwrite), combinational read, a read of an entry being
// written returns the old value, IDX_W parameter.
// =============================================================================
`timescale 1ns/1ps
module bht_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;

  logic       clk = 1'b0;
  logic       rst_n;
  logic [5:0] rd_idx, wr_idx;
  logic       wr_en, wr_taken, taken;
  logic [1:0] rd_idx4, wr_idx4;
  logic       wr_en4, taken4;

  always #5 clk = ~clk;

  bht dut_bht (.i_clk(clk), .i_rst_n(rst_n), .i_rd_idx(rd_idx), .o_taken(taken),
               .i_wr_en(wr_en), .i_wr_idx(wr_idx), .i_wr_taken(wr_taken));

  bht #(.IDX_W(2)) dut_bht_4 (.i_clk(clk), .i_rst_n(rst_n), .i_rd_idx(rd_idx4), .o_taken(taken4),
                              .i_wr_en(wr_en4), .i_wr_idx(wr_idx4), .i_wr_taken(wr_taken));

  task automatic write(input int idx, input logic tk);
    @(negedge clk); wr_idx = 6'(idx); wr_taken = tk; wr_en = 1;
    @(posedge clk); #1; wr_en = 0;
  endtask

  task automatic run_tests();
    wr_en = 0; wr_en4 = 0; wr_idx = 0; wr_idx4 = 0; wr_taken = 0; rd_idx = 0; rd_idx4 = 0;
    rst_n = 1; #1 rst_n = 0; #2; rst_n = 1;

    for (int k = 0; k < 64; k++) begin
      rd_idx = 6'(k); #1;
      error_count += check($sformatf("reset entry %0d Not Taken", k), taken, 1'b0);
    end

    write(10, 1);
    rd_idx = 10; #1 error_count += check("entry 10 taken after update", taken, 1'b1);
    rd_idx = 11; #1 error_count += check("entry 11 unaffected", taken, 1'b0);
    rd_idx = 9;  #1 error_count += check("entry 9 unaffected",  taken, 1'b0);

    // write enable low: no change
    @(negedge clk); wr_idx = 6'd20; wr_taken = 1; wr_en = 0;
    @(posedge clk); #1;
    rd_idx = 20; #1 error_count += check("no write when wr_en = 0", taken, 1'b0);

    // read of an entry being written returns the old value
    @(negedge clk); rd_idx = 10; wr_idx = 6'd10; wr_taken = 0; wr_en = 1; #1;
    error_count += check("same-cycle read returns old value", taken, 1'b1);
    @(posedge clk); #1; wr_en = 0;
    error_count += check("last-time rule: overwritten to Not Taken", taken, 1'b0);

    write(63, 1);
    rd_idx = 63; #1 error_count += check("entry 63 taken", taken, 1'b1);

    // IDX_W = 2 instance (4 entries)
    @(negedge clk); wr_idx4 = 2'd3; wr_taken = 1; wr_en4 = 1;
    @(posedge clk); #1; wr_en4 = 0;
    rd_idx4 = 3; #1 error_count += check("IDX_W=2 entry 3 taken", taken4, 1'b1);
    rd_idx4 = 2; #1 error_count += check("IDX_W=2 entry 2 Not Taken", taken4, 1'b0);

    // reset clears again
    rst_n = 0; #1 rst_n = 1;
    rd_idx = 63; #1 error_count += check("reset clears entry 63", taken, 1'b0);
    report("bht_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
