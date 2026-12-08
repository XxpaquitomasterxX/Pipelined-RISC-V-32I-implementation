// =============================================================================
// branch_cmp_tb.sv - testbench for branch_cmp (Section 4.5.6, Table 4.12)
// o_eq = a == b, o_lt = signed a < b, o_ltu = unsigned a < b
// =============================================================================
`timescale 1ns/1ps
module branch_cmp_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;
  logic [31:0] a, b;
  logic        eq, lt, ltu;

  branch_cmp dut_branch_cmp (.i_a(a), .i_b(b), .o_eq(eq), .o_lt(lt), .o_ltu(ltu));

  task automatic t(input string name, input logic [31:0] x, input logic [31:0] z,
                   input logic e, input logic l, input logic lu);
    a = x; b = z; #1;
    error_count += check(name, {eq, lt, ltu}, {e, l, lu});
  endtask

  task automatic run_tests();
    t("equal",          32'd7,          32'd7,          1, 0, 0);
    t("0 < 1",          32'd0,          32'd1,          0, 1, 1);
    t("-1 vs 1",        32'hFFFF_FFFF,  32'd1,          0, 1, 0);
    t("1 vs -1",        32'd1,          32'hFFFF_FFFF,  0, 0, 1);
    t("MIN vs MAX",     32'h8000_0000,  32'h7FFF_FFFF,  0, 1, 0);
    t("MAX vs MIN",     32'h7FFF_FFFF,  32'h8000_0000,  0, 0, 1);
    t("-2 vs -1",       32'hFFFF_FFFE,  32'hFFFF_FFFF,  0, 1, 1);
    t("both zero",      32'd0,          32'd0,          1, 0, 0);
    report("branch_cmp_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
