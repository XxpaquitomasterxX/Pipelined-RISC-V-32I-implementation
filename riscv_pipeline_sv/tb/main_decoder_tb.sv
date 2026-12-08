// =============================================================================
// main_decoder_tb.sv - testbench for main_decoder (Tables 5.1, 5.2, 5.3)
// Expected vector (14 bits) = {reg_write, rs_rd, use_rs1, use_rs2, imm_sel[2:0],
//                              mem_write, mem_read, wb_sel[1:0], branch, jal, jalr}
// Don't-care entries are expected to be driven 0 (Section 5.2).
// =============================================================================
`timescale 1ns/1ps
module main_decoder_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;

  logic [31:0] instr;
  logic        reg_write, rs_rd, use_rs1, use_rs2, mem_write, mem_read, branch, jal, jalr;
  logic [2:0]  imm_sel;
  logic [1:0]  wb_sel;

  main_decoder dut_main_decoder (
    .i_opcode(instr[6:0]), .i_funct3(instr[14:12]), .i_funct7(instr[31:25]),
    .o_reg_write(reg_write), .o_rs_rd(rs_rd), .o_use_rs1(use_rs1), .o_use_rs2(use_rs2),
    .o_imm_sel(imm_sel), .o_mem_write(mem_write), .o_mem_read(mem_read),
    .o_wb_sel(wb_sel), .o_branch(branch), .o_jal(jal), .o_jalr(jalr)
  );

  // Table 5.2 rows
  //                                 rw rs u1 u2 imm  mw mr wb  br j  jr
  localparam logic [13:0] ROW_R     = 14'b1_1_1_1_000_0_0_00_0_0_0;
  localparam logic [13:0] ROW_I     = 14'b1_1_1_0_000_0_0_00_0_0_0;
  localparam logic [13:0] ROW_LOAD  = 14'b1_1_1_0_000_0_1_01_0_0_0;
  localparam logic [13:0] ROW_STORE = 14'b0_1_1_1_001_1_0_00_0_0_0;
  localparam logic [13:0] ROW_BR    = 14'b0_1_1_1_010_0_0_00_1_0_0;
  localparam logic [13:0] ROW_JAL   = 14'b1_0_0_0_100_0_0_10_0_1_0;
  localparam logic [13:0] ROW_JALR  = 14'b1_1_1_0_000_0_0_10_0_0_1;
  localparam logic [13:0] ROW_LUI   = 14'b1_0_0_0_011_0_0_00_0_0_0;
  localparam logic [13:0] ROW_AUIPC = 14'b1_0_0_0_011_0_0_11_0_0_0;
  localparam logic [13:0] ROW_NOP   = 14'b0_0_0_0_000_0_0_00_0_0_0;

  task automatic t(input string name, input logic [31:0] ins, input logic [13:0] exp);
    instr = ins; #1;
    error_count += check(name,
      {reg_write, rs_rd, use_rs1, use_rs2, imm_sel, mem_write, mem_read, wb_sel, branch, jal, jalr},
      exp);
  endtask

  task automatic run_tests();
    // R-type: every valid funct3 / funct7 combination
    t("ADD",  rv_add (1, 2, 3), ROW_R);  t("SUB",  rv_sub (1, 2, 3), ROW_R);
    t("SLL",  rv_sll (1, 2, 3), ROW_R);  t("SLT",  rv_slt (1, 2, 3), ROW_R);
    t("SLTU", rv_sltu(1, 2, 3), ROW_R);  t("XOR",  rv_xor (1, 2, 3), ROW_R);
    t("SRL",  rv_srl (1, 2, 3), ROW_R);  t("SRA",  rv_sra (1, 2, 3), ROW_R);
    t("OR",   rv_or  (1, 2, 3), ROW_R);  t("AND",  rv_and (1, 2, 3), ROW_R);
    // I-type ALU
    t("ADDI",  rv_addi (1, 2, 5),  ROW_I); t("ADDI -1 (imm in funct7 bits)", rv_addi(1, 2, -1), ROW_I);
    t("SLTI",  rv_slti (1, 2, 5),  ROW_I); t("SLTIU", rv_sltiu(1, 2, 5), ROW_I);
    t("XORI",  rv_xori (1, 2, 5),  ROW_I); t("ORI",   rv_ori  (1, 2, 5), ROW_I);
    t("ANDI",  rv_andi (1, 2, 5),  ROW_I); t("SLLI",  rv_slli (1, 2, 5), ROW_I);
    t("SRLI",  rv_srli (1, 2, 5),  ROW_I); t("SRAI",  rv_srai (1, 2, 5), ROW_I);
    // Loads / stores
    t("LB",  rv_lb (1, 2, 0), ROW_LOAD); t("LH",  rv_lh (1, 2, 0), ROW_LOAD);
    t("LW",  rv_lw (1, 2, 0), ROW_LOAD); t("LBU", rv_lbu(1, 2, 0), ROW_LOAD);
    t("LHU", rv_lhu(1, 2, 0), ROW_LOAD);
    t("SB",  rv_sb (1, 2, 0), ROW_STORE); t("SH", rv_sh(1, 2, 0), ROW_STORE);
    t("SW",  rv_sw (1, 2, 0), ROW_STORE);
    // Branches
    t("BEQ",  rv_beq (1, 2, 8), ROW_BR); t("BNE",  rv_bne (1, 2, 8), ROW_BR);
    t("BLT",  rv_blt (1, 2, 8), ROW_BR); t("BGE",  rv_bge (1, 2, 8), ROW_BR);
    t("BLTU", rv_bltu(1, 2, 8), ROW_BR); t("BGEU", rv_bgeu(1, 2, 8), ROW_BR);
    // Jumps and upper immediates
    t("JAL",   rv_jal  (1, 16),       ROW_JAL);
    t("JALR",  rv_jalr (1, 2, 4),     ROW_JALR);
    t("LUI",   rv_lui  (1, 32'h12345), ROW_LUI);
    t("AUIPC", rv_auipc(1, 32'h12345), ROW_AUIPC);

    // ---- Invalid / unsupported -> NOP row (FR-04, Section 5.3)
    t("FENCE",  rv_fence(),  ROW_NOP);
    t("PAUSE",  rv_pause(),  ROW_NOP);
    t("ECALL",  rv_ecall(),  ROW_NOP);
    t("EBREAK", rv_ebreak(), ROW_NOP);
    t("opcode 0000000",  32'h0000_0000, ROW_NOP);
    t("opcode 1111111",  32'hFFFF_FFFF, ROW_NOP);
    t("LOAD funct3 011", enc_i(0, 2, 3'b011, 1, OP_LOAD), ROW_NOP);
    t("LOAD funct3 110", enc_i(0, 2, 3'b110, 1, OP_LOAD), ROW_NOP);
    t("LOAD funct3 111", enc_i(0, 2, 3'b111, 1, OP_LOAD), ROW_NOP);
    t("STORE funct3 011", enc_s(0, 1, 2, 3'b011, OP_STORE), ROW_NOP);
    t("STORE funct3 100", enc_s(0, 1, 2, 3'b100, OP_STORE), ROW_NOP);
    t("BRANCH funct3 010", enc_b(8, 1, 2, 3'b010), ROW_NOP);
    t("BRANCH funct3 011", enc_b(8, 1, 2, 3'b011), ROW_NOP);
    t("JALR funct3 001",   enc_i(4, 2, 3'b001, 1, OP_JALR), ROW_NOP);
    t("SLLI funct7 0100000", enc_r(7'b0100000, 5, 2, 3'b001, 1, OP_IMM), ROW_NOP);
    t("SRLI funct7 0000001", enc_r(7'b0000001, 5, 2, 3'b101, 1, OP_IMM), ROW_NOP);
    t("OP funct7 0000001 (MUL)", enc_r(7'b0000001, 3, 2, 3'b000, 1, OP_REG), ROW_NOP);
    t("OP funct7 0100000 funct3 001", enc_r(7'b0100000, 3, 2, 3'b001, 1, OP_REG), ROW_NOP);
    t("OP funct7 0100000 funct3 111", enc_r(7'b0100000, 3, 2, 3'b111, 1, OP_REG), ROW_NOP);

    report("main_decoder_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
