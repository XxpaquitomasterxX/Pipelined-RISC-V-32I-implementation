// =============================================================================
// mem_stage_tb.sv - testbench for mem_stage (Sections 4.2.4, 4.4.4, 8.5, 8.6,
// 11.4; MR-03, MR-04, FR-06, FR-07)
// =============================================================================
`timescale 1ns/1ps
module mem_stage_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;

  logic        clk = 1'b0;
  logic        reg_write, mem_write, mem_read;
  logic [1:0]  wb_sel;
  logic [2:0]  funct3;
  logic [31:0] alu_result, store_data, pc_plus4, pc_imm;
  logic [4:0]  rd;
  logic [31:0] load_data, mem_fwd_data, o_alu_result, o_pc_plus4, o_pc_imm;
  logic        o_reg_write;
  logic [1:0]  o_wb_sel;
  logic [4:0]  o_rd;

  always #5 clk = ~clk;

  mem_stage dut_mem_stage (
    .i_clk(clk), .i_reg_write(reg_write), .i_mem_write(mem_write), .i_mem_read(mem_read),
    .i_wb_sel(wb_sel), .i_funct3(funct3), .i_alu_result(alu_result), .i_store_data(store_data),
    .i_pc_plus4(pc_plus4), .i_pc_imm(pc_imm), .i_rd(rd),
    .o_load_data(load_data), .o_mem_fwd_data(mem_fwd_data), .o_reg_write(o_reg_write),
    .o_wb_sel(o_wb_sel), .o_alu_result(o_alu_result), .o_pc_plus4(o_pc_plus4),
    .o_pc_imm(o_pc_imm), .o_rd(o_rd)
  );

  task automatic store(input logic [2:0] f3, input logic [31:0] addr, input logic [31:0] v);
    @(negedge clk); funct3 = f3; alu_result = addr; store_data = v; mem_write = 1; mem_read = 0;
    @(posedge clk); #1; mem_write = 0;
  endtask

  task automatic load(input string name, input logic [2:0] f3, input logic [31:0] addr,
                      input logic [31:0] exp);
    funct3 = f3; alu_result = addr; mem_read = 1; mem_write = 0; #1;
    error_count += check(name, load_data, exp);
  endtask

  task automatic run_tests();
    reg_write = 1; mem_write = 0; mem_read = 0; wb_sel = 2'b01; funct3 = 3'b010;
    alu_result = 0; store_data = 0; pc_plus4 = 32'h0000_0104; pc_imm = 32'h0000_5100; rd = 5'd7;

    store(3'b010, 32'h0000_0100, 32'h0000_0000);
    store(3'b010, 32'h0000_0104, 32'h0000_0000);
    store(3'b010, 32'h0000_0100, 32'h8899_AABB);        // SW
    load("LW  0x100", 3'b010, 32'h0000_0100, 32'h8899_AABB);
    load("LB  0x100 (0xBB sign-ext)", 3'b000, 32'h0000_0100, 32'hFFFF_FFBB);
    load("LBU 0x100", 3'b100, 32'h0000_0100, 32'h0000_00BB);
    load("LH  0x102 (0x8899)", 3'b001, 32'h0000_0102, 32'hFFFF_8899);
    load("LHU 0x102", 3'b101, 32'h0000_0102, 32'h0000_8899);
    load("LH  unaligned 0x101 (0x99AA)", 3'b001, 32'h0000_0101, 32'hFFFF_99AA);
    store(3'b000, 32'h0000_0101, 32'h1234_5677);        // SB
    load("SB wrote one byte", 3'b010, 32'h0000_0100, 32'h8899_77BB);
    store(3'b001, 32'h0000_0103, 32'h0000_1122);        // SH unaligned
    load("SH unaligned 0x103 low word",  3'b010, 32'h0000_0100, 32'h2299_77BB);
    load("SH unaligned 0x103 high byte", 3'b100, 32'h0000_0104, 32'h0000_0011);
    load("upper address bits ignored (0x1100 -> 0x100)", 3'b010, 32'h0000_1100, 32'h2299_77BB);

    // forward-data mux: d0 alu, d1 alu, d2 pc_plus4, d3 pc_imm
    alu_result = 32'h0000_0ABC;
    wb_sel = 2'b00; #1 error_count += check("fwd data wb_sel 00 -> alu_result", mem_fwd_data, 32'h0ABC);
    wb_sel = 2'b01; #1 error_count += check("fwd data wb_sel 01 -> alu_result", mem_fwd_data, 32'h0ABC);
    wb_sel = 2'b10; #1 error_count += check("fwd data wb_sel 10 -> pc_plus4",   mem_fwd_data, 32'h0104);
    wb_sel = 2'b11; #1 error_count += check("fwd data wb_sel 11 -> pc_imm",     mem_fwd_data, 32'h5100);

    // pass-through
    error_count += check("pass {reg_write, wb_sel, rd}", {o_reg_write, o_wb_sel, o_rd}, {1'b1, 2'b11, 5'd7});
    error_count += check("pass alu_result", o_alu_result, 32'h0ABC);
    error_count += check("pass pc_plus4",   o_pc_plus4,   32'h0104);
    error_count += check("pass pc_imm",     o_pc_imm,     32'h5100);
    report("mem_stage_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
