// =============================================================================
// ex_mem_reg_tb.sv - testbench for ex_mem_reg (Section 4.3, Tables 4.7 / 4.8)
// 141 bits: capture, hold (cen = 0), clear (to 0) and reset (to 0).
// =============================================================================
`timescale 1ns/1ps
module ex_mem_reg_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;

  logic clk = 1'b0;
  logic rst_n, cen, clr;

  logic        reg_write, mem_write, mem_read;
  logic [1:0]  wb_sel;
  logic [2:0]  funct3;
  logic [31:0] alu_result, store_data, pc_plus4, pc_imm;
  logic [4:0]  rd;
  logic        o_reg_write, o_mem_write, o_mem_read;
  logic [1:0]  o_wb_sel;
  logic [2:0]  o_funct3;
  logic [31:0] o_alu_result, o_store_data, o_pc_plus4, o_pc_imm;
  logic [4:0]  o_rd;

  always #5 clk = ~clk;

  ex_mem_reg dut_ex_mem_reg (
    .i_clk(clk), .i_rst_n(rst_n), .i_cen(cen), .i_clr(clr),
    .i_reg_write(reg_write), .i_wb_sel(wb_sel), .i_mem_write(mem_write), .i_mem_read(mem_read),
    .i_funct3(funct3), .i_alu_result(alu_result), .i_store_data(store_data),
    .i_pc_plus4(pc_plus4), .i_pc_imm(pc_imm), .i_rd(rd),
    .o_reg_write(o_reg_write), .o_wb_sel(o_wb_sel), .o_mem_write(o_mem_write), .o_mem_read(o_mem_read),
    .o_funct3(o_funct3), .o_alu_result(o_alu_result), .o_store_data(o_store_data),
    .o_pc_plus4(o_pc_plus4), .o_pc_imm(o_pc_imm), .o_rd(o_rd)
  );

  localparam int W = 141;

  function automatic logic [W-1:0] out_vec();
    return {o_reg_write, o_wb_sel, o_mem_write, o_mem_read, o_funct3,
            o_alu_result, o_store_data, o_pc_plus4, o_pc_imm, o_rd};
  endfunction
  task automatic drive(input logic [W-1:0] v);
    {reg_write, wb_sel, mem_write, mem_read, funct3, alu_result, store_data, pc_plus4, pc_imm, rd} = v;
  endtask

  task automatic run_tests();
    logic [W-1:0] a, b;
    a = {$urandom(), $urandom(), $urandom(), $urandom(), $urandom()};
    b = ~a;
    cen = 1; clr = 0; drive(a);
    rst_n = 1; #1 rst_n = 0; #2;
    error_count += check_w("reset: all fields 0", out_vec(), '0);
    @(negedge clk); rst_n = 1;
    @(posedge clk); #1;
    error_count += check_w("load pattern A", out_vec(), a);
    @(negedge clk); drive(b);
    @(posedge clk); #1;
    error_count += check_w("load pattern ~A", out_vec(), b);
    @(negedge clk); cen = 0; drive(a);
    @(posedge clk); #1;
    error_count += check_w("cen = 0 holds", out_vec(), b);
    @(negedge clk); clr = 1;
    @(posedge clk); #1;
    error_count += check_w("clear to 0", out_vec(), '0);
    report("ex_mem_reg_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
