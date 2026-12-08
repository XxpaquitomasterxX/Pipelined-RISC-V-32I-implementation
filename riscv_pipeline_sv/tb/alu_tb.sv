// =============================================================================
// alu_tb.sv - testbench for alu (Table 5.4; v0.7 Table 4.14)
// Every operation with typical and edge operands (0, -1, max, min); flags are
// independent of the operation.
// =============================================================================
`timescale 1ns/1ps
module alu_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;

  logic [31:0] a, b, y;
  logic [3:0]  ctrl;
  logic        eq, lt, ltu;

  alu dut_alu (.i_a(a), .i_b(b), .i_alu_ctrl(ctrl), .o_result(y),
               .o_alu_eq(eq), .o_alu_lt(lt), .o_alu_ltu(ltu));

  localparam logic [31:0] MAX = 32'h7FFF_FFFF, MIN = 32'h8000_0000, M1 = 32'hFFFF_FFFF;

  task automatic t(input string name, input logic [3:0] op, input logic [31:0] x,
                   input logic [31:0] z, input logic [31:0] exp);
    ctrl = op; a = x; b = z; #1;
    error_count += check(name, y, exp);
  endtask

  task automatic f(input string name, input logic [31:0] x, input logic [31:0] z,
                   input logic e, input logic l, input logic lu);
    a = x; b = z; #1;
    error_count += check({name, " flags"}, {eq, lt, ltu}, {e, l, lu});
  endtask

  task automatic run_tests();
    t("ADD 3+4",            4'b0000, 32'd3, 32'd4, 32'd7);
    t("ADD -1+1 wraps",     4'b0000, M1, 32'd1, 32'd0);
    t("ADD MAX+1",          4'b0000, MAX, 32'd1, MIN);
    t("SUB 3-4",            4'b0001, 32'd3, 32'd4, M1);
    t("SUB MIN-1",          4'b0001, MIN, 32'd1, MAX);
    t("SLL 1<<31",          4'b0010, 32'd1, 32'd31, MIN);
    t("SLL uses b[4:0]",    4'b0010, 32'd1, 32'h0000_0024, 32'd16);   // 36 -> 4
    t("SLT -1<1",           4'b0011, M1, 32'd1, 32'd1);
    t("SLT 1<-1",           4'b0011, 32'd1, M1, 32'd0);
    t("SLT MIN<MAX",        4'b0011, MIN, MAX, 32'd1);
    t("SLTU 1<0xFFFFFFFF",  4'b0100, 32'd1, M1, 32'd1);
    t("SLTU 0xFFFFFFFF<1",  4'b0100, M1, 32'd1, 32'd0);
    t("SLTU equal",         4'b0100, 32'd5, 32'd5, 32'd0);
    t("XOR",                4'b0101, 32'hF0F0_F0F0, 32'hFF00_FF00, 32'h0FF0_0FF0);
    t("SRL MIN>>31",        4'b0110, MIN, 32'd31, 32'd1);
    t("SRL -1>>4",          4'b0110, M1, 32'd4, 32'h0FFF_FFFF);
    t("SRA MIN>>31",        4'b0111, MIN, 32'd31, M1);
    t("SRA -16>>2",         4'b0111, 32'hFFFF_FFF0, 32'd2, 32'hFFFF_FFFC);
    t("SRA positive",       4'b0111, 32'h4000_0000, 32'd4, 32'h0400_0000);
    t("OR",                 4'b1000, 32'hF0F0_0000, 32'h0000_0F0F, 32'hF0F0_0F0F);
    t("AND",                4'b1001, 32'hFF00_FF00, 32'h0F0F_0F0F, 32'h0F00_0F00);
    t("PASS_B",             4'b1010, 32'h1111_1111, 32'h1234_5000, 32'h1234_5000);
    t("others (1011) ADD",  4'b1011, 32'd10, 32'd20, 32'd30);
    t("others (1111) ADD",  4'b1111, 32'd10, 32'd20, 32'd30);

    // flags: {eq, lt, ltu}
    ctrl = 4'b1010;   // flags must not depend on the operation
    f("5 vs 5",   32'd5, 32'd5, 1, 0, 0);
    f("-1 vs 1",  M1,    32'd1, 0, 1, 0);
    f("1 vs -1",  32'd1, M1,    0, 0, 1);
    f("MIN vs MAX", MIN, MAX,   0, 1, 0);
    f("0 vs 1",   32'd0, 32'd1, 0, 1, 1);
    report("alu_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
