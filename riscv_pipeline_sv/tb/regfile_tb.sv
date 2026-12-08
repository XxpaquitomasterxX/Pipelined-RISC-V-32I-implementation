// =============================================================================
// regfile_tb.sv - testbench for regfile (Sections 4.5.3, 8.9; FR-05, HR-05)
// Checks: reset clears, write on rising edge, x0 hardwired, two read ports,
// write-to-read bypass in the same cycle (not for x0), write enable, high-Z
// when i_rs_rd = 0.
// =============================================================================
`timescale 1ns/1ps
module regfile_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;

  logic        clk = 1'b0;
  logic        rst_n;
  logic [4:0]  rs1, rs2, rd;
  logic        rs_rd, rd_wr;
  logic [31:0] wdata, rdata1, rdata2;

  always #5 clk = ~clk;

  regfile dut_regfile (
    .i_clk(clk), .i_rst_n(rst_n), .i_rs1(rs1), .i_rs2(rs2), .i_rd(rd),
    .i_rs_rd(rs_rd), .i_rd_wr(rd_wr), .i_w_data(wdata),
    .o_rdata1(rdata1), .o_rdata2(rdata2)
  );

  task automatic write_reg(input int r, input logic [31:0] v);
    @(negedge clk); rd = 5'(r); wdata = v; rd_wr = 1;
    @(posedge clk); #1; rd_wr = 0;
  endtask

  task automatic run_tests();
    rs_rd = 1; rd_wr = 0; rd = 0; wdata = 0; rs1 = 0; rs2 = 0;
    rst_n = 1; #1 rst_n = 0; #2; rst_n = 1;

    // reset value of every register
    for (int r = 0; r < 32; r++) begin
      rs1 = 5'(r); rs2 = 5'(31 - r); #1;
      error_count += check($sformatf("reset x%0d (port 1)", r), rdata1, 32'h0);
      error_count += check($sformatf("reset x%0d (port 2)", 31 - r), rdata2, 32'h0);
    end

    // write x1..x31 with distinct values, read back on both ports
    for (int r = 1; r < 32; r++) write_reg(r, 32'h1000_0000 + r * 32'h0101);
    for (int r = 1; r < 32; r++) begin
      rs1 = 5'(r); rs2 = 5'(r); #1;
      error_count += check($sformatf("read x%0d port 1", r), rdata1, 32'h1000_0000 + r * 32'h0101);
      error_count += check($sformatf("read x%0d port 2", r), rdata2, 32'h1000_0000 + r * 32'h0101);
    end

    // x0 is hardwired to zero (FR-05)
    write_reg(0, 32'hFFFF_FFFF);
    rs1 = 0; rs2 = 0; #1;
    error_count += check("x0 after write (port 1)", rdata1, 32'h0);
    error_count += check("x0 after write (port 2)", rdata2, 32'h0);

    // write is on the rising edge only
    @(negedge clk); rd = 5'd5; wdata = 32'hABCD_0005; rd_wr = 1; rs1 = 5'd6; rs2 = 5'd7; #1;
    error_count += check("x5 not written before edge (via x6 port)", rdata1, 32'h1000_0000 + 6 * 32'h0101);
    @(posedge clk); #1; rd_wr = 0;
    rs1 = 5'd5; #1 error_count += check("x5 written on edge", rdata1, 32'hABCD_0005);

    // write-to-read bypass (D-06): read returns the data being written
    @(negedge clk); rd = 5'd9; wdata = 32'h9999_0009; rd_wr = 1; rs1 = 5'd9; rs2 = 5'd9; #1;
    error_count += check("bypass port 1", rdata1, 32'h9999_0009);
    error_count += check("bypass port 2", rdata2, 32'h9999_0009);
    rs2 = 5'd10; #1;
    error_count += check("no bypass for another register", rdata2, 32'h1000_0000 + 10 * 32'h0101);
    rd_wr = 0; #1;
    error_count += check("no bypass when rd_wr = 0", rdata1, 32'h1000_0000 + 9 * 32'h0101);
    @(posedge clk); #1;
    error_count += check("rd_wr = 0 does not write", rdata1, 32'h1000_0000 + 9 * 32'h0101);

    // no bypass for x0
    @(negedge clk); rd = 5'd0; wdata = 32'h5555_5555; rd_wr = 1; rs1 = 5'd0; #1;
    error_count += check("no bypass for x0", rdata1, 32'h0);
    @(posedge clk); #1; rd_wr = 0;

    // read enable
    rs_rd = 0; rs1 = 5'd3; rs2 = 5'd4; #1;
    error_count += check("rs_rd = 0 port 1 high-Z", rdata1, {32{1'bz}});
    error_count += check("rs_rd = 0 port 2 high-Z", rdata2, {32{1'bz}});
    rs_rd = 1;

    // asynchronous reset clears everything
    #2 rst_n = 0; #1 rst_n = 1;
    rs1 = 5'd31; rs2 = 5'd5; #1;
    error_count += check("x31 cleared by reset", rdata1, 32'h0);
    error_count += check("x5 cleared by reset",  rdata2, 32'h0);

    report("regfile_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
