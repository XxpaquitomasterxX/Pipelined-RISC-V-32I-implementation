// =============================================================================
// tb_pkg.sv  (testbench only - not synthesizable)
// Shared verification helpers:
//   * check()      : self-checking compare (VR-04)
//   * report()     : PASS / FAIL line
//   * rv_*()       : RV32I instruction encoders written from the RISC-V ISA
//                    manual instruction formats (Appendix B). They do NOT use
//                    riscv_pkg, so the testbenches stay independent of the RTL.
// =============================================================================
`timescale 1ns/1ps
package tb_pkg;

  // ---------------------------------------------------------------------------
  // Checking
  // ---------------------------------------------------------------------------
  // Returns 1 (and prints) when actual !== expected. 4-state compare, so X and
  // Z must match exactly. Use: error_count += check("name", actual, expected);
  function automatic int check(input string name,
                               input logic [63:0] actual,
                               input logic [63:0] expected);
    if (actual !== expected) begin
      $display("  [FAIL] %s : actual = 0x%0h, expected = 0x%0h", name, actual, expected);
      return 1;
    end
    return 0;
  endfunction

  // Same as check() for wide vectors (whole pipeline-register contents).
  function automatic int check_w(input string name,
                                 input logic [255:0] actual,
                                 input logic [255:0] expected);
    if (actual !== expected) begin
      $display("  [FAIL] %s :\n         actual   = 0x%0h\n         expected = 0x%0h",
               name, actual, expected);
      return 1;
    end
    return 0;
  endfunction

  function automatic void report(input string tb_name, input int errors);
    if (errors == 0) $display("[%s] PASS", tb_name);
    else             $display("[%s] FAIL (%0d errors)", tb_name, errors);
  endfunction

  // ---------------------------------------------------------------------------
  // Raw RV32I formats (RISC-V Unprivileged ISA, Chapter 2)
  // ---------------------------------------------------------------------------
  localparam logic [6:0] OP_LUI    = 7'b0110111;
  localparam logic [6:0] OP_AUIPC  = 7'b0010111;
  localparam logic [6:0] OP_JAL    = 7'b1101111;
  localparam logic [6:0] OP_JALR   = 7'b1100111;
  localparam logic [6:0] OP_BRANCH = 7'b1100011;
  localparam logic [6:0] OP_LOAD   = 7'b0000011;
  localparam logic [6:0] OP_STORE  = 7'b0100011;
  localparam logic [6:0] OP_IMM    = 7'b0010011;
  localparam logic [6:0] OP_REG    = 7'b0110011;
  localparam logic [6:0] OP_FENCE  = 7'b0001111;
  localparam logic [6:0] OP_SYSTEM = 7'b1110011;

  function automatic logic [31:0] enc_r(input logic [6:0] f7, input int rs2, input int rs1,
                                        input logic [2:0] f3, input int rd, input logic [6:0] op);
    logic [4:0] r2, r1, d;
    r2 = rs2; r1 = rs1; d = rd;
    return {f7, r2, r1, f3, d, op};
  endfunction

  function automatic logic [31:0] enc_i(input int imm, input int rs1, input logic [2:0] f3,
                                        input int rd, input logic [6:0] op);
    logic [31:0] i; logic [4:0] r1, d;
    i = imm; r1 = rs1; d = rd;
    return {i[11:0], r1, f3, d, op};
  endfunction

  function automatic logic [31:0] enc_s(input int imm, input int rs2, input int rs1,
                                        input logic [2:0] f3, input logic [6:0] op);
    logic [31:0] i; logic [4:0] r2, r1;
    i = imm; r2 = rs2; r1 = rs1;
    return {i[11:5], r2, r1, f3, i[4:0], op};
  endfunction

  function automatic logic [31:0] enc_b(input int imm, input int rs2, input int rs1,
                                        input logic [2:0] f3);
    logic [31:0] i; logic [4:0] r2, r1;
    i = imm; r2 = rs2; r1 = rs1;
    return {i[12], i[10:5], r2, r1, f3, i[4:1], i[11], OP_BRANCH};
  endfunction

  // imm20 is the value placed in instr[31:12]
  function automatic logic [31:0] enc_u(input int imm20, input int rd, input logic [6:0] op);
    logic [31:0] i; logic [4:0] d;
    i = imm20; d = rd;
    return {i[19:0], d, op};
  endfunction

  function automatic logic [31:0] enc_j(input int imm, input int rd);
    logic [31:0] i; logic [4:0] d;
    i = imm; d = rd;
    return {i[20], i[10:1], i[11], i[19:12], d, OP_JAL};
  endfunction

  // ---------------------------------------------------------------------------
  // Mnemonics (offsets are byte offsets relative to the instruction's PC)
  // ---------------------------------------------------------------------------
  function automatic logic [31:0] rv_lui  (input int rd, input int imm20); return enc_u(imm20, rd, OP_LUI);   endfunction
  function automatic logic [31:0] rv_auipc(input int rd, input int imm20); return enc_u(imm20, rd, OP_AUIPC); endfunction
  function automatic logic [31:0] rv_jal  (input int rd, input int off);   return enc_j(off, rd);             endfunction
  function automatic logic [31:0] rv_jalr (input int rd, input int rs1, input int off); return enc_i(off, rs1, 3'b000, rd, OP_JALR); endfunction

  function automatic logic [31:0] rv_beq (input int rs1, input int rs2, input int off); return enc_b(off, rs2, rs1, 3'b000); endfunction
  function automatic logic [31:0] rv_bne (input int rs1, input int rs2, input int off); return enc_b(off, rs2, rs1, 3'b001); endfunction
  function automatic logic [31:0] rv_blt (input int rs1, input int rs2, input int off); return enc_b(off, rs2, rs1, 3'b100); endfunction
  function automatic logic [31:0] rv_bge (input int rs1, input int rs2, input int off); return enc_b(off, rs2, rs1, 3'b101); endfunction
  function automatic logic [31:0] rv_bltu(input int rs1, input int rs2, input int off); return enc_b(off, rs2, rs1, 3'b110); endfunction
  function automatic logic [31:0] rv_bgeu(input int rs1, input int rs2, input int off); return enc_b(off, rs2, rs1, 3'b111); endfunction

  function automatic logic [31:0] rv_lb (input int rd, input int rs1, input int off); return enc_i(off, rs1, 3'b000, rd, OP_LOAD); endfunction
  function automatic logic [31:0] rv_lh (input int rd, input int rs1, input int off); return enc_i(off, rs1, 3'b001, rd, OP_LOAD); endfunction
  function automatic logic [31:0] rv_lw (input int rd, input int rs1, input int off); return enc_i(off, rs1, 3'b010, rd, OP_LOAD); endfunction
  function automatic logic [31:0] rv_lbu(input int rd, input int rs1, input int off); return enc_i(off, rs1, 3'b100, rd, OP_LOAD); endfunction
  function automatic logic [31:0] rv_lhu(input int rd, input int rs1, input int off); return enc_i(off, rs1, 3'b101, rd, OP_LOAD); endfunction

  function automatic logic [31:0] rv_sb(input int rs2, input int rs1, input int off); return enc_s(off, rs2, rs1, 3'b000, OP_STORE); endfunction
  function automatic logic [31:0] rv_sh(input int rs2, input int rs1, input int off); return enc_s(off, rs2, rs1, 3'b001, OP_STORE); endfunction
  function automatic logic [31:0] rv_sw(input int rs2, input int rs1, input int off); return enc_s(off, rs2, rs1, 3'b010, OP_STORE); endfunction

  function automatic logic [31:0] rv_addi (input int rd, input int rs1, input int imm); return enc_i(imm, rs1, 3'b000, rd, OP_IMM); endfunction
  function automatic logic [31:0] rv_slti (input int rd, input int rs1, input int imm); return enc_i(imm, rs1, 3'b010, rd, OP_IMM); endfunction
  function automatic logic [31:0] rv_sltiu(input int rd, input int rs1, input int imm); return enc_i(imm, rs1, 3'b011, rd, OP_IMM); endfunction
  function automatic logic [31:0] rv_xori (input int rd, input int rs1, input int imm); return enc_i(imm, rs1, 3'b100, rd, OP_IMM); endfunction
  function automatic logic [31:0] rv_ori  (input int rd, input int rs1, input int imm); return enc_i(imm, rs1, 3'b110, rd, OP_IMM); endfunction
  function automatic logic [31:0] rv_andi (input int rd, input int rs1, input int imm); return enc_i(imm, rs1, 3'b111, rd, OP_IMM); endfunction
  function automatic logic [31:0] rv_slli (input int rd, input int rs1, input int sh);  return enc_r(7'b0000000, sh, rs1, 3'b001, rd, OP_IMM); endfunction
  function automatic logic [31:0] rv_srli (input int rd, input int rs1, input int sh);  return enc_r(7'b0000000, sh, rs1, 3'b101, rd, OP_IMM); endfunction
  function automatic logic [31:0] rv_srai (input int rd, input int rs1, input int sh);  return enc_r(7'b0100000, sh, rs1, 3'b101, rd, OP_IMM); endfunction

  function automatic logic [31:0] rv_add (input int rd, input int rs1, input int rs2); return enc_r(7'b0000000, rs2, rs1, 3'b000, rd, OP_REG); endfunction
  function automatic logic [31:0] rv_sub (input int rd, input int rs1, input int rs2); return enc_r(7'b0100000, rs2, rs1, 3'b000, rd, OP_REG); endfunction
  function automatic logic [31:0] rv_sll (input int rd, input int rs1, input int rs2); return enc_r(7'b0000000, rs2, rs1, 3'b001, rd, OP_REG); endfunction
  function automatic logic [31:0] rv_slt (input int rd, input int rs1, input int rs2); return enc_r(7'b0000000, rs2, rs1, 3'b010, rd, OP_REG); endfunction
  function automatic logic [31:0] rv_sltu(input int rd, input int rs1, input int rs2); return enc_r(7'b0000000, rs2, rs1, 3'b011, rd, OP_REG); endfunction
  function automatic logic [31:0] rv_xor (input int rd, input int rs1, input int rs2); return enc_r(7'b0000000, rs2, rs1, 3'b100, rd, OP_REG); endfunction
  function automatic logic [31:0] rv_srl (input int rd, input int rs1, input int rs2); return enc_r(7'b0000000, rs2, rs1, 3'b101, rd, OP_REG); endfunction
  function automatic logic [31:0] rv_sra (input int rd, input int rs1, input int rs2); return enc_r(7'b0100000, rs2, rs1, 3'b101, rd, OP_REG); endfunction
  function automatic logic [31:0] rv_or  (input int rd, input int rs1, input int rs2); return enc_r(7'b0000000, rs2, rs1, 3'b110, rd, OP_REG); endfunction
  function automatic logic [31:0] rv_and (input int rd, input int rs1, input int rs2); return enc_r(7'b0000000, rs2, rs1, 3'b111, rd, OP_REG); endfunction

  function automatic logic [31:0] rv_nop   (); return 32'h0000_0013; endfunction  // addi x0,x0,0
  function automatic logic [31:0] rv_fence (); return 32'h0ff0_000f; endfunction
  function automatic logic [31:0] rv_pause (); return 32'h0100_000f; endfunction
  function automatic logic [31:0] rv_ecall (); return 32'h0000_0073; endfunction
  function automatic logic [31:0] rv_ebreak(); return 32'h0010_0073; endfunction

endpackage
