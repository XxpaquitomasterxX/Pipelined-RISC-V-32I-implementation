// =============================================================================
// id_ex_reg_tb.sv - testbench for id_ex_reg (Section 4.3, Tables 4.7 / 4.8;
// PR-01, PR-02, D-08, TR-03)
// 190 bits. Every field must be captured, cleared to 0 (bubble) by i_clr even
// when i_cen = 0, held when i_cen = 0, and reset to 0.
// =============================================================================
`timescale 1ns/1ps
module id_ex_reg_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;

  logic clk = 1'b0;
  logic rst_n, cen, clr;

  // inputs
  logic        reg_write, mem_write, mem_read, alu_src_b, jal, jalr;
  logic [1:0]  wb_sel;
  logic [3:0]  alu_ctrl;
  logic [2:0]  funct3;
  logic [31:0] rs1_data, rs2_data, imm, pc, pc_plus4;
  logic [4:0]  rs1, rs2, rd;
  // outputs
  logic        o_reg_write, o_mem_write, o_mem_read, o_alu_src_b, o_jal, o_jalr;
  logic [1:0]  o_wb_sel;
  logic [3:0]  o_alu_ctrl;
  logic [2:0]  o_funct3;
  logic [31:0] o_rs1_data, o_rs2_data, o_imm, o_pc, o_pc_plus4;
  logic [4:0]  o_rs1, o_rs2, o_rd;

  always #5 clk = ~clk;

  id_ex_reg dut_id_ex_reg (
    .i_clk(clk), .i_rst_n(rst_n), .i_cen(cen), .i_clr(clr),
    .i_reg_write(reg_write), .i_wb_sel(wb_sel), .i_mem_write(mem_write), .i_mem_read(mem_read),
    .i_alu_ctrl(alu_ctrl), .i_alu_src_b(alu_src_b), .i_jal(jal), .i_jalr(jalr), .i_funct3(funct3),
    .i_rs1_data(rs1_data), .i_rs2_data(rs2_data), .i_imm(imm), .i_pc(pc), .i_pc_plus4(pc_plus4),
    .i_rs1(rs1), .i_rs2(rs2), .i_rd(rd),
    .o_reg_write(o_reg_write), .o_wb_sel(o_wb_sel), .o_mem_write(o_mem_write), .o_mem_read(o_mem_read),
    .o_alu_ctrl(o_alu_ctrl), .o_alu_src_b(o_alu_src_b), .o_jal(o_jal), .o_jalr(o_jalr), .o_funct3(o_funct3),
    .o_rs1_data(o_rs1_data), .o_rs2_data(o_rs2_data), .o_imm(o_imm), .o_pc(o_pc), .o_pc_plus4(o_pc_plus4),
    .o_rs1(o_rs1), .o_rs2(o_rs2), .o_rd(o_rd)
  );

  localparam int W = 190;

  function automatic logic [W-1:0] out_vec();
    return {o_reg_write, o_wb_sel, o_mem_write, o_mem_read, o_alu_ctrl, o_alu_src_b, o_jal, o_jalr,
            o_funct3, o_rs1_data, o_rs2_data, o_imm, o_pc, o_pc_plus4, o_rs1, o_rs2, o_rd};
  endfunction

  task automatic drive(input logic [W-1:0] v);
    {reg_write, wb_sel, mem_write, mem_read, alu_ctrl, alu_src_b, jal, jalr, funct3,
     rs1_data, rs2_data, imm, pc, pc_plus4, rs1, rs2, rd} = v;
  endtask

  task automatic run_tests();
    logic [W-1:0] a, b, held;
    a = {$urandom(), $urandom(), $urandom(), $urandom(), $urandom(), $urandom()};
    b = ~a;
    cen = 1; clr = 0; drive(a);
    rst_n = 1; #1 rst_n = 0; #2;
    error_count += check_w("reset: all fields 0", out_vec(), '0);
    @(negedge clk); rst_n = 1;

    @(posedge clk); #1;
    error_count += check_w("load pattern A (all 190 bits)", out_vec(), a);
    @(negedge clk); drive(b);
    @(posedge clk); #1;
    error_count += check_w("load pattern ~A (all 190 bits)", out_vec(), b);

    held = b;
    @(negedge clk); cen = 0; drive(a);
    @(posedge clk); #1;
    error_count += check_w("cen = 0 holds", out_vec(), held);

    @(negedge clk); cen = 0; clr = 1;
    @(posedge clk); #1;
    error_count += check_w("clear (bubble) wins over cen = 0", out_vec(), '0);

    @(negedge clk); cen = 1; clr = 1; drive(b);
    @(posedge clk); #1;
    error_count += check_w("clear with cen = 1", out_vec(), '0);
    report("id_ex_reg_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
