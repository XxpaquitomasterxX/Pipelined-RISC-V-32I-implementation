// =============================================================================
// riscv_mcu_top_tb.sv - core-level testbench for riscv_mcu_top
//
// Derived from the specification, not from the RTL (VR-08):
//   * Directed programs for every scenario of Tables 10.7 (HZ-xx),
//     11.5 (FW-xx) and 12.10 (BP-xx), each with a cycle-count check.
//   * Expected cycle count (Sections 2.4, 6.2, 12.9): the instruction with
//     dynamic index n (0 = first instruction after reset) is in EXE in cycle
//         3 + n + stalls + mispredictions + 2 x jumps
//     The program ends with a halt "jal x0, 0"; the test measures the cycle in
//     which the halt reaches EXE and compares it with the formula using the
//     hand-derived stall / misprediction / jump counts of each scenario.
//   * Every program is also run on a golden instruction-set simulator (ISS)
//     written from the RV32I ISA and Sections 5.3 / 8 of the spec. At the end
//     the 32 registers and the whole data memory must match (FR-08: pipelining
//     is invisible to software).
//   * The ISS also models the 1-bit BHT + BTB of Section 12 to predict the
//     exact number of mispredictions of the long mixed program.
//
// Observation uses only the hierarchical paths of Table 7.2 (and the
// documented ports of the level-2 modules).
// Program files are written by the testbench and loaded with $readmemh, one
// byte per line (VR-02, VR-07).
// =============================================================================
`timescale 1ns/1ps
module riscv_mcu_top_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;

  logic clk = 1'b0;
  logic rst_n = 1'b1;
  always #5 clk = ~clk;

  riscv_mcu_top dut_riscv_mcu_top (.i_clk(clk), .i_rst_n(rst_n));

  // ===========================================================================
  // Program builder with labels
  // ===========================================================================
  localparam int K_BEQ = 0, K_BNE = 1, K_BLT = 2, K_BGE = 3, K_BLTU = 4, K_BGEU = 5,
                 K_JAL = 6, K_ADDI_ADDR = 7;

  logic [31:0] prog [0:1023];
  int          prog_len;
  int          lbl_pos  [0:63];
  int          fix_idx  [0:255];
  int          fix_kind [0:255];
  int          fix_a    [0:255];
  int          fix_b    [0:255];
  int          fix_lbl  [0:255];
  int          n_fix;
  logic [7:0]  dmem_init [0:4095];
  logic [31:0] halt_pc;

  task automatic p_new();
    prog_len = 0; n_fix = 0;
    for (int k = 0; k < 64;   k++) lbl_pos[k]   = -1;
    for (int k = 0; k < 4096; k++) dmem_init[k] = 8'h00;
  endtask

  task automatic e(input logic [31:0] ins);
    prog[prog_len] = ins;
    prog_len++;
  endtask

  task automatic nops(input int n);
    for (int k = 0; k < n; k++) e(rv_nop());
  endtask

  task automatic place(input int l);
    lbl_pos[l] = prog_len;
  endtask

  // branch / jal / "addi rd, x0, address-of-label" to a label, patched later
  task automatic to_lbl(input int kind, input int a, input int b, input int l);
    fix_idx[n_fix] = prog_len; fix_kind[n_fix] = kind;
    fix_a[n_fix] = a; fix_b[n_fix] = b; fix_lbl[n_fix] = l;
    n_fix++;
    e(32'h0);
  endtask

  task automatic halt();
    halt_pc = 32'(prog_len * 4);
    e(rv_jal(0, 0));
  endtask

  function automatic logic [31:0] lbl_addr(input int l);
    return 32'(lbl_pos[l] * 4);
  endfunction

  task automatic set_word(input int addr, input logic [31:0] v);
    for (int k = 0; k < 4; k++) dmem_init[(addr + k) % 4096] = v[8*k +: 8];
  endtask

  task automatic finalize();
    int off;
    for (int f = 0; f < n_fix; f++) begin
      if (lbl_pos[fix_lbl[f]] < 0) $fatal(1, "undefined label %0d", fix_lbl[f]);
      off = (lbl_pos[fix_lbl[f]] - fix_idx[f]) * 4;
      case (fix_kind[f])
        K_BEQ:       prog[fix_idx[f]] = rv_beq (fix_a[f], fix_b[f], off);
        K_BNE:       prog[fix_idx[f]] = rv_bne (fix_a[f], fix_b[f], off);
        K_BLT:       prog[fix_idx[f]] = rv_blt (fix_a[f], fix_b[f], off);
        K_BGE:       prog[fix_idx[f]] = rv_bge (fix_a[f], fix_b[f], off);
        K_BLTU:      prog[fix_idx[f]] = rv_bltu(fix_a[f], fix_b[f], off);
        K_BGEU:      prog[fix_idx[f]] = rv_bgeu(fix_a[f], fix_b[f], off);
        K_JAL:       prog[fix_idx[f]] = rv_jal (fix_a[f], off);
        K_ADDI_ADDR: prog[fix_idx[f]] = rv_addi(fix_a[f], 0, lbl_pos[fix_lbl[f]] * 4);
        default:     $fatal(1, "bad fixup kind");
      endcase
    end
  endtask

  // Common preamble: 8 instructions, no hazards, registers ready afterwards.
  //   x1 = 0x100 (data base), x2 = 5, x3 = 6, x4 = 11, x5 = 3, then 3 NOPs.
  // Data memory: [0x100] = 0x11, [0x104] = 0, [0x108] = 0.
  localparam int PRE = 8;
  task automatic preamble();
    e(rv_addi(1, 0, 32'h100));
    e(rv_addi(2, 0, 5));
    e(rv_addi(3, 0, 6));
    e(rv_addi(4, 0, 11));
    e(rv_addi(5, 0, 3));
    nops(3);
    set_word(32'h100, 32'h0000_0011);
  endtask

  // ===========================================================================
  // Golden ISS (RV32I + Section 5.3 NOP rules + Section 8 memory) and a
  // reference model of the 1-bit BHT + BTB predictor (Section 12)
  // ===========================================================================
  logic [31:0] iss_regs [0:31];
  logic [7:0]  iss_dmem [0:4095];
  int          iss_n_dyn, iss_n_branch, iss_n_jump, iss_n_mispred;
  logic        m_bht   [0:63];
  logic        m_valid [0:63];
  logic [3:0]  m_tag   [0:63];
  logic [31:0] m_tgt   [0:63];

  function automatic logic [31:0] iss_fetch(input logic [31:0] pc);
    logic [31:0] w;
    for (int k = 0; k < 4; k++) begin
      int a;
      logic [31:0] wd;
      a  = (pc + k) % 4096;
      wd = ((a / 4) < prog_len) ? prog[a / 4] : rv_nop();
      w[8*k +: 8] = wd[8*(a % 4) +: 8];
    end
    return w;
  endfunction

  function automatic logic [31:0] iss_load(input logic [31:0] addr, input int nbytes);
    logic [31:0] w;
    w = 32'h0;
    for (int k = 0; k < nbytes; k++) w[8*k +: 8] = iss_dmem[(addr[11:0] + k) % 4096];
    return w;
  endfunction

  task automatic iss_store(input logic [31:0] addr, input logic [31:0] v, input int nbytes);
    for (int k = 0; k < nbytes; k++) iss_dmem[(addr[11:0] + k) % 4096] = v[8*k +: 8];
  endtask

  task automatic iss_run(input int max_steps);
    logic [31:0] pc, ins, imm_i, imm_s, imm_b, imm_u, imm_j, a, b, res, nxt;
    logic [6:0]  op, f7;
    logic [2:0]  f3;
    logic [4:0]  rd, r1, r2;
    logic        wr, taken, valid, pred;
    int          idx, steps;

    for (int r = 0; r < 32; r++) iss_regs[r] = 32'h0;
    for (int k = 0; k < 4096; k++) iss_dmem[k] = dmem_init[k];
    for (int k = 0; k < 64; k++) begin m_bht[k] = 0; m_valid[k] = 0; m_tag[k] = 0; m_tgt[k] = 0; end
    iss_n_dyn = 0; iss_n_branch = 0; iss_n_jump = 0; iss_n_mispred = 0;
    pc = 32'h0; steps = 0;

    while (pc != halt_pc && steps < max_steps) begin
      ins = iss_fetch(pc);
      op = ins[6:0]; rd = ins[11:7]; f3 = ins[14:12]; r1 = ins[19:15]; r2 = ins[24:20]; f7 = ins[31:25];
      imm_i = {{20{ins[31]}}, ins[31:20]};
      imm_s = {{20{ins[31]}}, ins[31:25], ins[11:7]};
      imm_b = {{19{ins[31]}}, ins[31], ins[7], ins[30:25], ins[11:8], 1'b0};
      imm_u = {ins[31:12], 12'h0};
      imm_j = {{11{ins[31]}}, ins[31], ins[19:12], ins[20], ins[30:21], 1'b0};
      a = iss_regs[r1]; b = iss_regs[r2];
      nxt = pc + 4; wr = 0; res = 0;

      // Table 5.3 validation (invalid -> NOP)
      case (op)
        7'b0110011: valid = (f7 == 7'b0000000) || (f7 == 7'b0100000 && (f3 == 3'b000 || f3 == 3'b101));
        7'b0010011: valid = (f3 == 3'b001) ? (f7 == 7'b0000000) :
                            (f3 == 3'b101) ? (f7 == 7'b0000000 || f7 == 7'b0100000) : 1'b1;
        7'b0000011: valid = (f3 == 3'b000 || f3 == 3'b001 || f3 == 3'b010 || f3 == 3'b100 || f3 == 3'b101);
        7'b0100011: valid = (f3 == 3'b000 || f3 == 3'b001 || f3 == 3'b010);
        7'b1100011: valid = (f3 != 3'b010 && f3 != 3'b011);
        7'b1100111: valid = (f3 == 3'b000);
        7'b1101111, 7'b0110111, 7'b0010111: valid = 1'b1;
        default:    valid = 1'b0;
      endcase

      if (valid) begin
        case (op)
          7'b0110011: begin  // OP
            wr = 1;
            case (f3)
              3'b000: res = (f7[5]) ? a - b : a + b;
              3'b001: res = a << b[4:0];
              3'b010: res = ($signed(a) < $signed(b)) ? 32'd1 : 32'd0;
              3'b011: res = (a < b) ? 32'd1 : 32'd0;
              3'b100: res = a ^ b;
              3'b101: res = (f7[5]) ? 32'($signed(a) >>> b[4:0]) : a >> b[4:0];
              3'b110: res = a | b;
              3'b111: res = a & b;
            endcase
          end
          7'b0010011: begin  // OP-IMM
            wr = 1;
            case (f3)
              3'b000: res = a + imm_i;
              3'b001: res = a << ins[24:20];
              3'b010: res = ($signed(a) < $signed(imm_i)) ? 32'd1 : 32'd0;
              3'b011: res = (a < imm_i) ? 32'd1 : 32'd0;
              3'b100: res = a ^ imm_i;
              3'b101: res = (f7[5]) ? 32'($signed(a) >>> ins[24:20]) : a >> ins[24:20];
              3'b110: res = a | imm_i;
              3'b111: res = a & imm_i;
            endcase
          end
          7'b0000011: begin  // LOAD
            wr = 1;
            case (f3)
              3'b000: begin res = iss_load(a + imm_i, 1); res = {{24{res[7]}},  res[7:0]};  end
              3'b001: begin res = iss_load(a + imm_i, 2); res = {{16{res[15]}}, res[15:0]}; end
              3'b010:       res = iss_load(a + imm_i, 4);
              3'b100:       res = iss_load(a + imm_i, 1);
              default:      res = iss_load(a + imm_i, 2);   // 101 LHU
            endcase
          end
          7'b0100011: begin  // STORE
            case (f3)
              3'b000:  iss_store(a + imm_s, b, 1);
              3'b001:  iss_store(a + imm_s, b, 2);
              default: iss_store(a + imm_s, b, 4);
            endcase
          end
          7'b1100011: begin  // BRANCH (+ predictor reference model)
            case (f3)
              3'b000: taken = (a == b);
              3'b001: taken = (a != b);
              3'b100: taken = ($signed(a) <  $signed(b));
              3'b101: taken = ($signed(a) >= $signed(b));
              3'b110: taken = (a <  b);
              default: taken = (a >= b);
            endcase
            idx  = pc[7:2];
            pred = m_valid[idx] && (m_tag[idx] == pc[11:8]) && m_bht[idx];
            if ((pred != taken) || (pred && taken && (m_tgt[idx] != pc + imm_b))) iss_n_mispred++;
            m_bht[idx] = taken;
            if (taken) begin m_valid[idx] = 1; m_tag[idx] = pc[11:8]; m_tgt[idx] = pc + imm_b; end
            iss_n_branch++;
            if (taken) nxt = pc + imm_b;
          end
          7'b1101111: begin wr = 1; res = pc + 4; nxt = pc + imm_j; iss_n_jump++; end              // JAL
          7'b1100111: begin wr = 1; res = pc + 4; nxt = (a + imm_i) & ~32'h1; iss_n_jump++; end  // JALR
          7'b0110111: begin wr = 1; res = imm_u; end                                              // LUI
          7'b0010111: begin wr = 1; res = pc + imm_u; end                                         // AUIPC
          default: ;
        endcase
      end

      if (wr && rd != 0) iss_regs[rd] = res;
      pc = nxt;
      iss_n_dyn++;
      steps++;
    end
    if (pc != halt_pc) $display("  [WARN] ISS did not reach the halt in %0d steps", max_steps);
  endtask

  // ===========================================================================
  // Running a program on the DUT and counting pipeline events (Table 7.2)
  // ===========================================================================
  int          c_halt, n_stall, n_idr, n_exr, n_upd;
  logic [31:0] watch_ex_pc, watch_id_pc;
  logic [1:0]  rec_fwd_a, rec_fwd_b;
  logic        rec_fwd_br_a, rec_fwd_br_b;
  int          n_pred_taken_watch;
  int          run_id = 0;

  task automatic run_prog(input int max_cycles);
    int    fd, cyc;
    bit    halted;
    string fimem, fdmem;
    logic [31:0] w;

    finalize();
    run_id++;
    fimem = $sformatf("riscv_mcu_top_tb_prog_%0d.hex", run_id);
    fdmem = $sformatf("riscv_mcu_top_tb_data_%0d.hex", run_id);

    // instruction memory image: program, then NOPs (one byte per line, little-endian)
    fd = $fopen(fimem, "w");
    for (int k = 0; k < 1024; k++) begin
      w = (k < prog_len) ? prog[k] : rv_nop();
      for (int bb = 0; bb < 4; bb++) $fdisplay(fd, "%02h", w[8*bb +: 8]);
    end
    $fclose(fd);
    fd = $fopen(fdmem, "w");
    for (int k = 0; k < 4096; k++) $fdisplay(fd, "%02h", dmem_init[k]);
    $fclose(fd);

    @(negedge clk);
    rst_n = 1; #1 rst_n = 0;
    $readmemh(fimem, dut_riscv_mcu_top.u_if.u_imem.mem_array);
    $readmemh(fdmem, dut_riscv_mcu_top.u_mem.u_dmem.mem_array);
    @(negedge clk);
    rst_n = 1;                       // released at a falling edge: cycle 1 starts
    cyc = 1; halted = 0;
    n_stall = 0; n_idr = 0; n_exr = 0; n_upd = 0; c_halt = -1;
    rec_fwd_a = 2'bxx; rec_fwd_b = 2'bxx; rec_fwd_br_a = 1'bx; rec_fwd_br_b = 1'bx;
    n_pred_taken_watch = 0;

    while (!halted && cyc <= max_cycles) begin
      #1;  // sample mid-cycle (just after the falling edge)
      if (dut_riscv_mcu_top.u_exe.o_exe_redirect && dut_riscv_mcu_top.u_id_ex.o_pc == halt_pc) begin
        halted = 1;
        c_halt = cyc;
      end else begin
        // stall cycles that cost a cycle (a stall overlapped by an EXE redirect does not)
        if (!dut_riscv_mcu_top.u_hdu.o_if_id_en && !dut_riscv_mcu_top.u_exe.o_exe_redirect) n_stall++;
        if (dut_riscv_mcu_top.u_id.o_id_redirect)  n_idr++;
        if (dut_riscv_mcu_top.u_exe.o_exe_redirect) n_exr++;
        if (dut_riscv_mcu_top.u_id.o_bp_update)    n_upd++;
        if (watch_ex_pc != 0 && dut_riscv_mcu_top.u_id_ex.o_pc == watch_ex_pc) begin
          rec_fwd_a = dut_riscv_mcu_top.u_fwd.o_fwd_a;
          rec_fwd_b = dut_riscv_mcu_top.u_fwd.o_fwd_b;
        end
        if (watch_id_pc != 0 && dut_riscv_mcu_top.u_if_id.o_pc == watch_id_pc &&
            dut_riscv_mcu_top.u_hdu.o_if_id_en && !dut_riscv_mcu_top.u_exe.o_exe_redirect) begin
          rec_fwd_br_a = dut_riscv_mcu_top.u_fwd.o_fwd_br_a;
          rec_fwd_br_b = dut_riscv_mcu_top.u_fwd.o_fwd_br_b;
          if (dut_riscv_mcu_top.u_if_id.o_pred_taken) n_pred_taken_watch++;
        end
        @(negedge clk);
        cyc++;
      end
    end
    // drain: the instructions ahead of the halt finish MEM and WB
    repeat (3) @(negedge clk);

    iss_run(100000);
  endtask

  // ===========================================================================
  // Checks
  // ===========================================================================
  // Cycle-count check (Section 12.9 formula with hand-derived event counts)
  task automatic expect_timing(input string name, input int n_dyn, input int stalls,
                               input int mispred, input int jumps, input int updates);
    error_count += check({name, ": halt reached"},           (c_halt > 0), 1'b1);
    error_count += check({name, ": stall cycles"},           n_stall, stalls);
    error_count += check({name, ": mispredictions (ID)"},    n_idr,   mispred);
    error_count += check({name, ": jump redirects (EXE)"},   n_exr,   jumps);
    error_count += check({name, ": predictor updates"},      n_upd,   updates);
    error_count += check({name, ": dynamic instr. (ISS)"},   iss_n_dyn, n_dyn);
    error_count += check({name, ": cycle count"},            c_halt,
                         3 + n_dyn + stalls + mispred + 2 * jumps);
  endtask

  // Architectural state against the golden ISS (FR-08)
  task automatic expect_iss_state(input string name);
    int errs;
    errs = 0;
    for (int r = 0; r < 32; r++)
      errs += check($sformatf("%s: x%0d vs ISS", name, r),
                    dut_riscv_mcu_top.u_id.u_regfile.regs[r], iss_regs[r]);
    for (int k = 0; k < 4096; k++)
      errs += check($sformatf("%s: dmem[0x%03h] vs ISS", name, k),
                    dut_riscv_mcu_top.u_mem.u_dmem.mem_array[k], iss_dmem[k]);
    error_count += errs;
  endtask

  task automatic expect_reg(input string name, input int r, input logic [31:0] v);
    error_count += check($sformatf("%s: x%0d", name, r), dut_riscv_mcu_top.u_id.u_regfile.regs[r], v);
  endtask

  task automatic expect_mem_word(input string name, input int addr, input logic [31:0] v);
    logic [31:0] w;
    for (int k = 0; k < 4; k++) w[8*k +: 8] = dut_riscv_mcu_top.u_mem.u_dmem.mem_array[(addr + k) % 4096];
    error_count += check($sformatf("%s: mem[0x%0h]", name, addr), w, v);
  endtask

  task automatic expect_not_in_predictor(input string name, input logic [31:0] pc);
    error_count += check({name, ": BTB valid = 0"},
                         dut_riscv_mcu_top.u_bpu.u_btb.valid_array[pc[7:2]], 1'b0);
    error_count += check({name, ": BHT = Not Taken"},
                         dut_riscv_mcu_top.u_bpu.u_bht.bht_array[pc[7:2]], 1'b0);
  endtask

  task automatic new_test();
    p_new(); watch_ex_pc = 0; watch_id_pc = 0;
  endtask

  // ===========================================================================
  // Directed scenarios
  // ===========================================================================
  task automatic hazard_tests();
    // HZ-01: lw x6,0(x1); add x7,x6,x4 -> 1 stall, then MEM/WB forwarding
    new_test(); preamble();
    e(rv_lw(6, 1, 0)); e(rv_add(7, 6, 4)); halt();
    watch_ex_pc = 32'h24; run_prog(200);
    expect_timing("HZ-01", PRE + 2, 1, 0, 0, 0);
    expect_reg("HZ-01", 7, 32'h11 + 32'd11);
    error_count += check("HZ-01: fwd_a = 01 (MEM/WB)", rec_fwd_a, 2'b01);
    expect_iss_state("HZ-01");

    // HZ-02: rs2 match
    new_test(); preamble();
    e(rv_lw(6, 1, 0)); e(rv_add(7, 4, 6)); halt();
    watch_ex_pc = 32'h24; run_prog(200);
    expect_timing("HZ-02", PRE + 2, 1, 0, 0, 0);
    expect_reg("HZ-02", 7, 32'h1C);
    error_count += check("HZ-02: fwd_b = 01 (MEM/WB)", rec_fwd_b, 2'b01);
    expect_iss_state("HZ-02");

    // HZ-03: lw x6,0(x1); sw x6,4(x1) -> 1 stall; stored value = loaded value
    new_test(); preamble();
    e(rv_lw(6, 1, 0)); e(rv_sw(6, 1, 4)); halt();
    watch_ex_pc = 32'h24; run_prog(200);
    expect_timing("HZ-03", PRE + 2, 1, 0, 0, 0);
    expect_mem_word("HZ-03", 32'h104, 32'h11);
    error_count += check("HZ-03: store data fwd_b = 01", rec_fwd_b, 2'b01);
    expect_iss_state("HZ-03");

    // HZ-04: lw x0,0(x1); add x7,x0,x4 -> no stall (x0)
    new_test(); preamble();
    e(rv_lw(0, 1, 0)); e(rv_add(7, 0, 4)); halt();
    watch_ex_pc = 32'h24; run_prog(200);
    expect_timing("HZ-04", PRE + 2, 0, 0, 0, 0);
    expect_reg("HZ-04", 0, 32'h0);
    expect_reg("HZ-04", 7, 32'd11);
    error_count += check("HZ-04: fwd_a = 00", rec_fwd_a, 2'b00);
    expect_iss_state("HZ-04");

    // HZ-05: lw x6; nop; add x7,x6,x4 -> no stall, MEM/WB forwarding
    new_test(); preamble();
    e(rv_lw(6, 1, 0)); e(rv_nop()); e(rv_add(7, 6, 4)); halt();
    watch_ex_pc = 32'h28; run_prog(200);
    expect_timing("HZ-05", PRE + 3, 0, 0, 0, 0);
    expect_reg("HZ-05", 7, 32'h1C);
    error_count += check("HZ-05: fwd_a = 01", rec_fwd_a, 2'b01);
    expect_iss_state("HZ-05");

    // HZ-06: add x6,x2,x3; beq x6,x4,L -> 1 stall, EX/MEM forwarding to the
    // comparator; first execution of a taken branch also mispredicts (BTB miss)
    new_test(); preamble();
    e(rv_add(6, 2, 3)); to_lbl(K_BEQ, 6, 4, 1); e(rv_addi(7, 0, 1)); place(1); e(rv_addi(8, 0, 2)); halt();
    watch_id_pc = 32'h24; run_prog(200);
    expect_timing("HZ-06", PRE + 3, 1, 1, 0, 1);
    expect_reg("HZ-06 (skipped)", 7, 32'h0);
    expect_reg("HZ-06", 8, 32'h2);
    error_count += check("HZ-06: fwd_br_a = 1", rec_fwd_br_a, 1'b1);
    expect_iss_state("HZ-06");

    // HZ-07: lw x6; beq x6,x0,L (not taken) -> 2 stalls; BP-06: one update
    new_test(); preamble();
    e(rv_lw(6, 1, 0)); to_lbl(K_BEQ, 6, 0, 1); e(rv_addi(7, 0, 1)); place(1); e(rv_addi(8, 0, 2)); halt();
    watch_id_pc = 32'h24; run_prog(200);
    expect_timing("HZ-07 / BP-06", PRE + 4, 2, 0, 0, 1);
    expect_reg("HZ-07", 7, 32'h1);
    expect_reg("HZ-07", 8, 32'h2);
    expect_iss_state("HZ-07");

    // HZ-08: lw x6; nop; beq x6,x0,L -> 1 stall, operand from RF bypass
    new_test(); preamble();
    e(rv_lw(6, 1, 0)); e(rv_nop()); to_lbl(K_BEQ, 6, 0, 1); e(rv_addi(7, 0, 1)); place(1); halt();
    watch_id_pc = 32'h28; run_prog(200);
    expect_timing("HZ-08", PRE + 4, 1, 0, 0, 1);
    error_count += check("HZ-08: fwd_br_a = 0 (RF bypass)", rec_fwd_br_a, 1'b0);
    expect_reg("HZ-08", 7, 32'h1);
    expect_iss_state("HZ-08");

    // HZ-09 / BP-07 (JAL): jal x10,L; beq x10,x0,M (wrong path) -> the branch
    // is stalled by jal's rd and flushed: no ID redirect, no predictor update
    new_test(); preamble();
    to_lbl(K_JAL, 10, 0, 1); to_lbl(K_BEQ, 10, 0, 2); place(2); e(rv_addi(7, 0, 1));
    place(1); e(rv_addi(8, 0, 2)); halt();
    run_prog(200);
    expect_timing("HZ-09 / BP-07 (JAL)", PRE + 2, 0, 0, 1, 0);
    expect_reg("HZ-09 link", 10, 32'h24);
    expect_reg("HZ-09 (wrong path)", 7, 32'h0);
    expect_reg("HZ-09 (PC = L)", 8, 32'h2);
    expect_not_in_predictor("HZ-09 wrong-path beq", 32'h24);
    expect_not_in_predictor("BP-08 jal", 32'h20);
    expect_iss_state("HZ-09");

    // HZ-10: lw x5,8(x1); jalr x0,0(x5) -> 1 stall, base forwarded from MEM/WB
    new_test(); preamble();
    e(rv_lw(5, 1, 8)); e(rv_jalr(0, 5, 0)); e(rv_addi(7, 0, 1)); e(rv_addi(9, 0, 1));
    place(1); e(rv_addi(8, 0, 2)); halt();
    set_word(32'h108, 32'(PRE * 4 + 16));   // address of label 1
    watch_ex_pc = 32'h24; run_prog(200);
    expect_timing("HZ-10", PRE + 3, 1, 0, 1, 0);
    error_count += check("HZ-10: JALR base fwd_a = 01", rec_fwd_a, 2'b01);
    expect_reg("HZ-10", 7, 32'h0);
    expect_reg("HZ-10", 9, 32'h0);
    expect_reg("HZ-10", 8, 32'h2);
    expect_not_in_predictor("BP-08 jalr", 32'h24);
    expect_iss_state("HZ-10");

    // HZ-11: lw x5; addi x7,x2,5 -> no stall (rs2 field holds immediate 5)
    new_test(); preamble();
    e(rv_lw(5, 1, 0)); e(rv_addi(7, 2, 5)); halt();
    run_prog(200);
    expect_timing("HZ-11", PRE + 2, 0, 0, 0, 0);
    expect_reg("HZ-11", 7, 32'd10);
    expect_iss_state("HZ-11");

    // HZ-12: lw x2; lui x7,0x10 -> no stall (rs1 field holds immediate bits = 2)
    new_test(); preamble();
    e(rv_lw(2, 1, 0)); e(rv_lui(7, 32'h10)); halt();
    error_count += check("HZ-12: lui rs1 field is x2", prog[PRE + 1][19:15], 5'd2);
    run_prog(200);
    expect_timing("HZ-12", PRE + 2, 0, 0, 0, 0);
    expect_reg("HZ-12", 7, 32'h0001_0000);
    expect_reg("HZ-12", 2, 32'h11);
    expect_iss_state("HZ-12");
  endtask

  task automatic forwarding_tests();
    // FW-01: add x6,x2,x3; sub x7,x6,x5 -> fwd_a = 10
    new_test(); preamble();
    e(rv_add(6, 2, 3)); e(rv_sub(7, 6, 5)); halt();
    watch_ex_pc = 32'h24; run_prog(200);
    expect_timing("FW-01", PRE + 2, 0, 0, 0, 0);
    error_count += check("FW-01: fwd_a = 10", rec_fwd_a, 2'b10);
    expect_reg("FW-01", 7, 32'd8);
    expect_iss_state("FW-01");

    // FW-02: add x6,x2,x3; nop; sub x7,x5,x6 -> fwd_b = 01
    new_test(); preamble();
    e(rv_add(6, 2, 3)); e(rv_nop()); e(rv_sub(7, 5, 6)); halt();
    watch_ex_pc = 32'h28; run_prog(200);
    expect_timing("FW-02", PRE + 3, 0, 0, 0, 0);
    error_count += check("FW-02: fwd_b = 01", rec_fwd_b, 2'b01);
    expect_reg("FW-02", 7, 32'hFFFF_FFF8);
    expect_iss_state("FW-02");

    // FW-03: add x2,x2,x3; add x2,x2,x4; add x2,x2,x5 -> third: fwd_a = 10
    new_test(); preamble();
    e(rv_add(2, 2, 3)); e(rv_add(2, 2, 4)); e(rv_add(2, 2, 5)); halt();
    watch_ex_pc = 32'h28; run_prog(200);
    expect_timing("FW-03", PRE + 3, 0, 0, 0, 0);
    error_count += check("FW-03: fwd_a = 10 (EX/MEM beats MEM/WB)", rec_fwd_a, 2'b10);
    expect_reg("FW-03", 2, 32'd25);
    expect_iss_state("FW-03");

    // FW-04: add x0,x2,x3; sub x7,x0,x5 -> fwd_a = 00; x7 = -x5
    new_test(); preamble();
    e(rv_add(0, 2, 3)); e(rv_sub(7, 0, 5)); halt();
    watch_ex_pc = 32'h24; run_prog(200);
    expect_timing("FW-04", PRE + 2, 0, 0, 0, 0);
    error_count += check("FW-04: fwd_a = 00", rec_fwd_a, 2'b00);
    expect_reg("FW-04", 7, 32'hFFFF_FFFD);
    expect_reg("FW-04", 0, 32'h0);
    expect_iss_state("FW-04");

    // FW-05: add x6,x2,x3; sw x6,0(x1) -> store data forwarded (fwd_b = 10)
    new_test(); preamble();
    e(rv_add(6, 2, 3)); e(rv_sw(6, 1, 0)); halt();
    watch_ex_pc = 32'h24; run_prog(200);
    expect_timing("FW-05", PRE + 2, 0, 0, 0, 0);
    error_count += check("FW-05: fwd_b = 10", rec_fwd_b, 2'b10);
    expect_mem_word("FW-05", 32'h100, 32'd11);
    expect_iss_state("FW-05");

    // FW-06: forwarded value = PC+imm (AUIPC), imm (LUI), PC+4 (JAL)
    new_test(); preamble();
    e(rv_auipc(6, 32'h1)); e(rv_add(7, 6, 0));          // pc 0x20 -> x6 = 0x1020
    e(rv_lui(8, 32'h12345)); e(rv_add(9, 8, 0));
    to_lbl(K_JAL, 10, 0, 1); place(1); e(rv_add(11, 10, 0)); halt();
    watch_ex_pc = 32'h24; run_prog(200);
    expect_timing("FW-06", PRE + 6, 0, 0, 1, 0);
    error_count += check("FW-06: AUIPC value fwd_a = 10", rec_fwd_a, 2'b10);
    expect_reg("FW-06 AUIPC", 7, 32'h0000_1020);
    expect_reg("FW-06 LUI",   9, 32'h1234_5000);
    expect_reg("FW-06 JAL",  11, 32'h0000_0034);
    expect_iss_state("FW-06");

    // FW-07: add x6; nop; nop; sub x7,x6,x5 -> RF bypass, fwd_a = 00
    new_test(); preamble();
    e(rv_add(6, 2, 3)); nops(2); e(rv_sub(7, 6, 5)); halt();
    watch_ex_pc = 32'h2C; run_prog(200);
    expect_timing("FW-07", PRE + 4, 0, 0, 0, 0);
    error_count += check("FW-07: fwd_a = 00", rec_fwd_a, 2'b00);
    expect_reg("FW-07", 7, 32'd8);
    expect_iss_state("FW-07");

    // FW-08: add x6; nop; beq x6,x4,L -> fwd_br_a = 1, no stall (taken: BTB miss)
    new_test(); preamble();
    e(rv_add(6, 2, 3)); e(rv_nop()); to_lbl(K_BEQ, 6, 4, 1); e(rv_addi(7, 0, 1));
    place(1); e(rv_addi(8, 0, 2)); halt();
    watch_id_pc = 32'h28; run_prog(200);
    expect_timing("FW-08", PRE + 4, 0, 1, 0, 1);
    error_count += check("FW-08: fwd_br_a = 1", rec_fwd_br_a, 1'b1);
    expect_reg("FW-08", 7, 32'h0);
    expect_reg("FW-08", 8, 32'h2);
    expect_iss_state("FW-08");

    // FW-09: addi x5,x0,T; jalr x1,0(x5) -> base from EX/MEM, target = T
    new_test(); preamble();
    to_lbl(K_ADDI_ADDR, 5, 0, 1); e(rv_jalr(1, 5, 0)); e(rv_addi(7, 0, 1));
    place(1); e(rv_addi(8, 0, 2)); halt();
    watch_ex_pc = 32'h24; run_prog(200);
    expect_timing("FW-09", PRE + 3, 0, 0, 1, 0);
    error_count += check("FW-09: fwd_a = 10", rec_fwd_a, 2'b10);
    expect_reg("FW-09 link", 1, 32'h28);
    expect_reg("FW-09", 7, 32'h0);
    expect_reg("FW-09", 8, 32'h2);
    expect_iss_state("FW-09");
  endtask

  task automatic prediction_tests();
    // BP-01: after reset any branch is predicted not taken
    new_test();
    to_lbl(K_BEQ, 0, 0, 1); e(rv_addi(7, 0, 1)); place(1); e(rv_addi(8, 0, 2)); halt();
    watch_id_pc = 32'h0; run_prog(200);
    expect_timing("BP-01", 2, 0, 1, 0, 1);   // taken, predicted NT -> 1 misprediction
    expect_reg("BP-01", 7, 32'h0);
    expect_iss_state("BP-01");

    // BP-02: taken branch executed twice: 2nd time predicted taken, 0 bubbles
    //   8: addi x6,x0,2 | 9: L: beq x0,x0,T | 10: addi x9 | 11: T: addi x6,x6,-1
    //  12: bne x6,x0,L (stalls 1 each time on x6) | 13: halt
    // mispredictions: beq 1st, bne 1st (taken), bne 2nd (predicted T, not taken)
    new_test(); preamble();
    e(rv_addi(6, 0, 2)); place(1); to_lbl(K_BEQ, 0, 0, 2); e(rv_addi(9, 9, 1));
    place(2); e(rv_addi(6, 6, -1)); to_lbl(K_BNE, 6, 0, 1); halt();
    watch_id_pc = 32'h24; run_prog(300);
    expect_timing("BP-02", PRE + 7, 2, 3, 0, 4);
    error_count += check("BP-02: beq predicted taken on 2nd execution", n_pred_taken_watch, 1);
    expect_reg("BP-02", 9, 32'h0);
    expect_iss_state("BP-02");

    // BP-03: loop of 10 iterations run twice (no data stalls: distance 2)
    //   inner bne: mispredicts at the first taken iteration and at the exit of
    //   each run (2 per run = 4); outer bne: 1st taken (BTB miss), 2nd not
    //   taken but predicted taken (2). Total 6.
    new_test(); preamble();
    e(rv_addi(7, 0, 2));
    place(1); e(rv_addi(6, 0, 10));
    place(2); e(rv_addi(6, 6, -1)); e(rv_nop()); to_lbl(K_BNE, 6, 0, 2);
    e(rv_addi(7, 7, -1)); e(rv_nop()); to_lbl(K_BNE, 7, 0, 1); halt();
    run_prog(1000);
    expect_timing("BP-03", PRE + 1 + 2 * (1 + 10 * 3 + 3), 0, 6, 0, 22);
    error_count += check("BP-03: ISS predictor model agrees", iss_n_mispred, 6);
    expect_reg("BP-03", 6, 32'h0);
    expect_reg("BP-03", 7, 32'h0);
    expect_iss_state("BP-03");

    // BP-04: not-taken branch executed repeatedly: never redirects, no BTB entry
    new_test(); preamble();
    e(rv_addi(6, 0, 3));
    place(1); to_lbl(K_BEQ, 2, 0, 2); e(rv_addi(6, 6, -1)); e(rv_nop()); to_lbl(K_BNE, 6, 0, 1);
    halt();
    place(2); e(rv_addi(9, 0, 1)); e(rv_jal(0, 0));
    run_prog(300);
    expect_timing("BP-04", PRE + 1 + 3 * 4, 0, 2, 0, 6);
    expect_not_in_predictor("BP-04 never-taken beq", 32'h24);
    expect_reg("BP-04", 9, 32'h0);
    expect_iss_state("BP-04");

    // BP-05: two branches 256 bytes apart (same index, different tag)
    //   A at 0x20 jumps to 0x11C; B at 0x120 (idx 8, tag 1) misses in the BTB
    new_test(); preamble();
    to_lbl(K_BEQ, 0, 0, 1);              // A (idx 8)
    nops(62);                            // fill indexes 9..70
    place(1); e(rv_addi(7, 0, 1));       // 0x11C
    to_lbl(K_BEQ, 0, 0, 2);              // B at 0x120 (idx 72)
    e(rv_addi(9, 0, 1));
    place(2); e(rv_addi(8, 0, 2)); halt();
    error_count += check("BP-05: B at 0x120", 32'(lbl_pos[1] * 4 + 4), 32'h120);
    watch_id_pc = 32'h120; run_prog(300);
    expect_timing("BP-05", PRE + 4, 0, 2, 0, 2);
    error_count += check("BP-05: B not predicted taken (tag mismatch)", n_pred_taken_watch, 0);
    error_count += check("BP-05: BTB tag now B's", dut_riscv_mcu_top.u_bpu.u_btb.tag_array[8], 4'h1);
    error_count += check("BP-05: BTB target now B's", dut_riscv_mcu_top.u_bpu.u_btb.target_array[8], 32'h128);
    expect_reg("BP-05", 7, 32'h1);
    expect_reg("BP-05", 9, 32'h0);
    expect_reg("BP-05", 8, 32'h2);
    expect_iss_state("BP-05");

    // BP-07 (JALR): branch in ID while JALR in EXE: no redirect, no update
    new_test(); preamble();
    to_lbl(K_ADDI_ADDR, 5, 0, 1); e(rv_nop()); e(rv_jalr(0, 5, 0));
    to_lbl(K_BEQ, 0, 0, 1); e(rv_addi(7, 0, 1)); place(1); e(rv_addi(8, 0, 2)); halt();
    run_prog(200);
    expect_timing("BP-07 (JALR)", PRE + 4, 0, 0, 1, 0);
    expect_not_in_predictor("BP-07 wrong-path beq", 32'h2C);
    expect_not_in_predictor("BP-08 jalr", 32'h28);
    expect_reg("BP-07", 7, 32'h0);
    expect_reg("BP-07", 8, 32'h2);
    expect_iss_state("BP-07");
  endtask

  // ===========================================================================
  // Mixed program: all 37 supported instructions, invalid encodings (FR-04),
  // unaligned accesses (FR-07), x0 (FR-05), loops, calls, every hazard type.
  // Compared with the ISS (registers + data memory, mispredictions, jumps,
  // branch updates) and with the CPI identity of Section 12.9.
  // ===========================================================================
  task automatic mixed_program_test();
    new_test();
    // --- init
    e(rv_lui(1, 32'h12345)); e(rv_addi(1, 1, 32'h678));        // x1 = 0x12345678
    e(rv_addi(2, 0, -1));                                      // x2 = -1
    e(rv_addi(3, 0, 32'h200));                                 // data base
    e(rv_addi(8, 0, 7));
    // --- R-type
    e(rv_add(10, 1, 2));  e(rv_sub(11, 1, 2));  e(rv_sll(12, 1, 8));  e(rv_slt(13, 2, 1));
    e(rv_sltu(14, 2, 1)); e(rv_xor(15, 1, 2));  e(rv_srl(16, 2, 8));  e(rv_sra(17, 2, 8));
    e(rv_or(18, 1, 8));   e(rv_and(19, 1, 8));
    // --- I-type
    e(rv_addi(20, 1, -2048)); e(rv_slti(21, 2, 0)); e(rv_sltiu(22, 8, -1)); e(rv_xori(23, 1, -1));
    e(rv_ori(24, 8, 32'h7F0)); e(rv_andi(25, 1, 32'h0F0)); e(rv_slli(26, 1, 31));
    e(rv_srli(27, 2, 1)); e(rv_srai(28, 11, 4)); e(rv_srai(29, 26, 31));
    // --- invalid / unsupported encodings execute as NOP (FR-04)
    e(rv_fence()); e(rv_pause()); e(rv_ecall()); e(rv_ebreak());
    e(32'hFFFF_FFFF); e(32'h0000_0000);
    e(enc_r(7'b0000001, 8, 1, 3'b000, 30, OP_REG));      // MUL x30 (not RV32I)
    e(enc_i(0, 3, 3'b011, 31, OP_LOAD));                 // LD (invalid funct3)
    e(enc_i(4, 1, 3'b001, 30, OP_JALR));                 // JALR funct3 001
    // --- x0 (FR-05)
    e(rv_addi(0, 0, 5)); e(rv_add(0, 1, 1)); e(rv_lui(0, 32'hFFFFF)); e(rv_add(9, 0, 0));
    // --- stores and loads, aligned / unaligned, all widths (FR-06, FR-07)
    e(rv_sw(1, 3, 0)); e(rv_sh(2, 3, 4)); e(rv_sb(8, 3, 7)); e(rv_sw(1, 3, 9));
    e(rv_lw(5, 3, 0)); e(rv_lh(6, 3, 4)); e(rv_lhu(7, 3, 4)); e(rv_lb(9, 3, 5));
    e(rv_lbu(30, 3, 5)); e(rv_lw(31, 3, 9));
    e(rv_add(31, 31, 5));                                 // load-use
    e(rv_sw(30, 3, 36)); e(rv_sw(9, 3, 40)); e(rv_sw(6, 3, 44)); e(rv_sw(7, 3, 48));  // keep loaded values
    e(rv_sw(31, 3, 16)); e(rv_lw(4, 3, 16)); e(rv_sw(4, 3, 20));   // load -> store
    e(rv_lw(0, 3, 0));                                    // load to x0
    e(rv_lh(16, 3, -2)); e(rv_sb(2, 3, -1)); e(rv_lw(4, 3, -4));
    // --- loop: sum 10..1 (branch depends on the instruction before: 1 stall)
    e(rv_addi(5, 0, 0)); e(rv_addi(6, 0, 10));
    place(1); e(rv_add(5, 5, 6)); e(rv_addi(6, 6, -1)); to_lbl(K_BNE, 6, 0, 1);
    e(rv_sw(5, 3, 24));
    // --- array write loop
    e(rv_addi(6, 0, 0)); e(rv_addi(7, 3, 64));
    place(2); e(rv_sw(6, 7, 0)); e(rv_addi(7, 7, 4)); e(rv_addi(6, 6, 1)); e(rv_slti(9, 6, 8));
    to_lbl(K_BNE, 9, 0, 2);
    // --- array read loop with load followed by a dependent branch (2 stalls)
    e(rv_addi(7, 3, 64)); e(rv_addi(10, 0, 0)); e(rv_addi(6, 0, 8));
    place(3); e(rv_lw(9, 7, 0)); to_lbl(K_BEQ, 9, 0, 4); e(rv_add(10, 10, 9));
    place(4); e(rv_addi(7, 7, 4)); e(rv_addi(6, 6, -1)); to_lbl(K_BNE, 6, 0, 3);
    e(rv_sw(10, 3, 28));
    // --- every branch type, taken and not taken
    to_lbl(K_BLT, 2, 0, 5);  e(rv_addi(20, 0, 1));       // -1 < 0: taken
    place(5); to_lbl(K_BGE, 2, 0, 9);                    // not taken
    to_lbl(K_BLTU, 0, 2, 6); e(rv_addi(21, 0, 1));       // 0 <u 0xFFFFFFFF: taken
    place(6); to_lbl(K_BGEU, 0, 2, 9);                   // not taken
    to_lbl(K_BLT, 0, 2, 9);                              // 0 < -1: not taken
    to_lbl(K_BGE, 0, 2, 7); e(rv_addi(22, 0, 1));        // 0 >= -1: taken
    place(7); to_lbl(K_BLTU, 2, 0, 9);                   // not taken
    to_lbl(K_BGEU, 2, 0, 8); e(rv_addi(23, 0, 1));       // taken
    place(8); to_lbl(K_BEQ, 1, 2, 9); to_lbl(K_BNE, 1, 1, 9);
    to_lbl(K_BEQ, 0, 0, 10);
    place(9); e(rv_addi(24, 0, 32'h55)); e(rv_addi(25, 0, 32'h55));   // must never run
    // --- call / return (JAL + JALR)
    place(10); to_lbl(K_JAL, 1, 0, 11); e(rv_addi(26, 0, 32'h33)); to_lbl(K_JAL, 0, 0, 12);
    place(11); e(rv_addi(27, 0, 32'h44)); e(rv_jalr(0, 1, 0));
    // --- JALR to an odd address (bit 0 cleared), AUIPC + forwarding, JAL link forwarding
    place(12); e(rv_auipc(25, 0)); e(rv_addi(25, 25, 17)); e(rv_jalr(26, 25, 0));
    e(rv_addi(28, 0, 1));                                // skipped (target = auipc + 16)
    e(rv_auipc(27, 32'h10)); e(rv_add(28, 27, 0));
    to_lbl(K_JAL, 29, 0, 13); place(13); e(rv_add(30, 29, 0));
    // --- load + JALR base dependency (HZ-10 style) through memory
    to_lbl(K_ADDI_ADDR, 11, 0, 14); e(rv_sw(11, 3, 32)); e(rv_lw(12, 3, 32)); e(rv_jalr(13, 12, 0));
    e(rv_addi(14, 0, 1));                                // skipped
    place(14); e(rv_addi(15, 0, 2));
    halt();
    set_word(32'h1FC, 32'hCAFE_F00D);
    run_prog(5000);

    expect_iss_state("MIXED");
    error_count += check("MIXED: halt reached",                (c_halt > 0), 1'b1);
    error_count += check("MIXED: mispredictions vs ISS model", n_idr, iss_n_mispred);
    error_count += check("MIXED: jump redirects vs ISS",       n_exr, iss_n_jump);
    error_count += check("MIXED: predictor updates = branches executed", n_upd, iss_n_branch);
    error_count += check("MIXED: cycle count = 3 + n + stalls + mispred + 2 x jumps",
                         c_halt, 3 + iss_n_dyn + n_stall + iss_n_mispred + 2 * iss_n_jump);
    error_count += check("MIXED: x24 (wrong-path code never ran)", dut_riscv_mcu_top.u_id.u_regfile.regs[24], 32'h7F7);
    $display("  [INFO] MIXED: %0d instructions, %0d cycles to halt in EXE, %0d stall cycles, %0d mispredictions, %0d jumps",
             iss_n_dyn, c_halt, n_stall, n_idr, n_exr);
  endtask

  // ===========================================================================
  // Reset values (TR-03, Section 6.2)
  // ===========================================================================
  task automatic reset_test();
    logic all_zero;
    @(negedge clk); rst_n = 0; #1;
    error_count += check("reset: PC = 0", dut_riscv_mcu_top.u_if.o_pc, 32'h0);
    error_count += check("reset: IF/ID instr = NOP", dut_riscv_mcu_top.u_if_id.o_instr, 32'h0000_0013);
    error_count += check("reset: IF/ID pred_taken = 0", dut_riscv_mcu_top.u_if_id.o_pred_taken, 1'b0);
    error_count += check("reset: ID/EX reg_write = 0", dut_riscv_mcu_top.u_id_ex.o_reg_write, 1'b0);
    error_count += check("reset: ID/EX jal/jalr = 0", {dut_riscv_mcu_top.u_id_ex.o_jal, dut_riscv_mcu_top.u_id_ex.o_jalr}, 2'b00);
    error_count += check("reset: EX/MEM mem_write = 0", dut_riscv_mcu_top.u_ex_mem.o_mem_write, 1'b0);
    error_count += check("reset: MEM/WB reg_write = 0", dut_riscv_mcu_top.u_mem_wb.o_reg_write, 1'b0);
    error_count += check("reset: BHT all Not Taken", dut_riscv_mcu_top.u_bpu.u_bht.bht_array, 64'h0);
    error_count += check("reset: BTB all invalid",  dut_riscv_mcu_top.u_bpu.u_btb.valid_array, 64'h0);
    all_zero = 1;
    for (int r = 0; r < 32; r++) if (dut_riscv_mcu_top.u_id.u_regfile.regs[r] !== 32'h0) all_zero = 0;
    error_count += check("reset: register file = 0", all_zero, 1'b1);
  endtask

  task automatic run_tests();
    reset_test();
    hazard_tests();
    forwarding_tests();
    prediction_tests();
    mixed_program_test();
    report("riscv_mcu_top_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
