// =============================================================================
// imm_gen_tb.sv - testbench for imm_gen (v0.7 Table 4.12, imm_sel of Table 5.1)
// Instructions are built with the ISA encoders of tb_pkg, so the expected
// immediate is the value that was encoded (independent of the RTL).
// =============================================================================
`timescale 1ns/1ps
module imm_gen_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;
  logic [31:0] instr, imm;
  logic [2:0]  sel;

  imm_gen dut_imm_gen (.i_instr(instr), .i_imm_sel(sel), .o_imm(imm));

  task automatic t(input string name, input logic [31:0] ins, input logic [2:0] s,
                   input logic [31:0] exp);
    instr = ins; sel = s; #1;
    error_count += check(name, imm, exp);
  endtask

  task automatic run_tests();
    // I-type (000)
    t("I addi +5",        rv_addi(1, 2, 5),       3'b000, 32'd5);
    t("I addi -5",        rv_addi(1, 2, -5),      3'b000, 32'hFFFF_FFFB);
    t("I lw +2047",       rv_lw(3, 4, 2047),      3'b000, 32'd2047);
    t("I jalr -2048",     rv_jalr(1, 5, -2048),   3'b000, 32'hFFFF_F800);
    // S-type (001)
    t("S sw +20",         rv_sw(5, 6, 20),        3'b001, 32'd20);
    t("S sb -8",          rv_sb(5, 6, -8),        3'b001, 32'hFFFF_FFF8);
    t("S sh -2048",       rv_sh(1, 2, -2048),     3'b001, 32'hFFFF_F800);
    // B-type (010)
    t("B beq +8",         rv_beq(1, 2, 8),        3'b010, 32'd8);
    t("B bne -16",        rv_bne(1, 2, -16),      3'b010, 32'hFFFF_FFF0);
    t("B blt +4094",      rv_blt(1, 2, 4094),     3'b010, 32'd4094);
    t("B bge -4096",      rv_bge(1, 2, -4096),    3'b010, 32'hFFFF_F000);
    t("B +2048 (bit 11)", rv_beq(0, 0, 2048),     3'b010, 32'd2048);
    // U-type (011)
    t("U lui 0x12345",    rv_lui(1, 32'h12345),   3'b011, 32'h1234_5000);
    t("U auipc 0xFFFFF",  rv_auipc(1, 32'hFFFFF), 3'b011, 32'hFFFF_F000);
    // J-type (100)
    t("J jal +2048",      rv_jal(1, 2048),        3'b100, 32'd2048);
    t("J jal -4",         rv_jal(1, -4),          3'b100, 32'hFFFF_FFFC);
    t("J jal +1048574",   rv_jal(0, 1048574),     3'b100, 32'h000F_FFFE);
    t("J jal -1048576",   rv_jal(0, -1048576),    3'b100, 32'hFFF0_0000);
    // other select codes -> 0
    t("sel 101 -> 0",     32'hFFFF_FFFF,          3'b101, 32'h0);
    t("sel 110 -> 0",     32'hFFFF_FFFF,          3'b110, 32'h0);
    t("sel 111 -> 0",     32'hFFFF_FFFF,          3'b111, 32'h0);
    report("imm_gen_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
