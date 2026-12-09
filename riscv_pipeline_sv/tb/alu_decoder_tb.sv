// =============================================================================
// alu_decoder_tb.sv - testbench for alu_decoder (Tables 5.4, 5.5)
// Expected vector = {alu_ctrl[3:0], alu_src_b}
// =============================================================================
`timescale 1ns/1ps
module alu_decoder_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;

  logic [31:0] instr;
  logic [3:0]  alu_ctrl;
  logic        alu_src_b;

  alu_decoder dut_alu_decoder (
    .i_opcode(instr[6:0]), .i_funct3(instr[14:12]), .i_funct7(instr[31:25]),
    .o_alu_ctrl(alu_ctrl), .o_alu_src_b(alu_src_b)
  );

  task automatic t(input string name, input logic [31:0] ins, input logic [3:0] ctrl,
                   input logic src_b);
    instr = ins; #1;
    error_count += check(name, {alu_ctrl, alu_src_b}, {ctrl, src_b});
  endtask

  task automatic run_tests();
    // R-type, src_b = 0
    t("ADD",  rv_add (1,2,3), 4'b0000, 0); t("SUB",  rv_sub (1,2,3), 4'b0001, 0);
    t("SLL",  rv_sll (1,2,3), 4'b0010, 0); t("SLT",  rv_slt (1,2,3), 4'b0011, 0);
    t("SLTU", rv_sltu(1,2,3), 4'b0100, 0); t("XOR",  rv_xor (1,2,3), 4'b0101, 0);
    t("SRL",  rv_srl (1,2,3), 4'b0110, 0); t("SRA",  rv_sra (1,2,3), 4'b0111, 0);
    t("OR",   rv_or  (1,2,3), 4'b1000, 0); t("AND",  rv_and (1,2,3), 4'b1001, 0);
    // I-type, src_b = 1
    t("ADDI",  rv_addi (1,2,7),  4'b0000, 1); t("ADDI -1024 (no SUBI)", rv_addi(1,2,-1024), 4'b0000, 1);
    // imm[11:5] = 0100000 (same bits as funct7 of SUB/SRA): ADDI must still add
    t("ADDI +1024 (imm[11:5] = 0100000, no SUBI)", rv_addi(1,2,1024), 4'b0000, 1);
    t("SLTI",  rv_slti (1,2,7),  4'b0011, 1); t("SLTIU", rv_sltiu(1,2,7), 4'b0100, 1);
    t("XORI",  rv_xori (1,2,7),  4'b0101, 1); t("ORI",   rv_ori  (1,2,7), 4'b1000, 1);
    t("ANDI",  rv_andi (1,2,7),  4'b1001, 1);
    t("SLLI",  rv_slli (1,2,3),  4'b0010, 1); t("SRLI",  rv_srli (1,2,3), 4'b0110, 1);
    t("SRAI",  rv_srai (1,2,3),  4'b0111, 1);
    // Loads and stores: ADD, imm
    t("LB",  rv_lb (1,2,4), 4'b0000, 1); t("LH",  rv_lh (1,2,4), 4'b0000, 1);
    t("LW",  rv_lw (1,2,4), 4'b0000, 1); t("LBU", rv_lbu(1,2,4), 4'b0000, 1);
    t("LHU", rv_lhu(1,2,4), 4'b0000, 1);
    t("SB",  rv_sb (1,2,4), 4'b0000, 1); t("SH",  rv_sh (1,2,4), 4'b0000, 1);
    t("SW",  rv_sw (1,2,4), 4'b0000, 1);
    // Branches: SUB (unused), rs2
    t("BEQ",  rv_beq (1,2,8), 4'b0001, 0); t("BNE",  rv_bne (1,2,8), 4'b0001, 0);
    t("BLT",  rv_blt (1,2,8), 4'b0001, 0); t("BGE",  rv_bge (1,2,8), 4'b0001, 0);
    t("BLTU", rv_bltu(1,2,8), 4'b0001, 0); t("BGEU", rv_bgeu(1,2,8), 4'b0001, 0);
    // LUI: PASS_B with imm
    t("LUI",   rv_lui(1, 32'hABCDE),   4'b1010, 1);
    // AUIPC, JAL, JALR: ADD (unused), 0
    t("AUIPC", rv_auipc(1, 32'hABCDE), 4'b0000, 0);
    t("JAL",   rv_jal(1, 64),          4'b0000, 0);
    t("JALR",  rv_jalr(1, 2, 4),       4'b0000, 0);
    // Invalid -> ADD, 0
    t("FENCE",  rv_fence(),  4'b0000, 0);
    t("ECALL",  rv_ecall(),  4'b0000, 0);
    t("EBREAK", rv_ebreak(), 4'b0000, 0);
    t("opcode 1111111", 32'hFFFF_FFFF, 4'b0000, 0);
    report("alu_decoder_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
