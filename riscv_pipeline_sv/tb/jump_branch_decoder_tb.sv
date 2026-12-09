// =============================================================================
// jump_branch_decoder_tb.sv - testbench for jump_branch_decoder
// (Section 4.5.7; v0.7 Table 4.15 and Section 4.4.7)
// o_pc_sel = jal | jalr | (branch & cond); o_clr = jalr.
// cond: BEQ eq, BNE ~eq, BLT lt, BGE ~lt, BLTU ltu, BGEU ~ltu, 010/011 -> 0.
// =============================================================================
`timescale 1ns/1ps
module jump_branch_decoder_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;

  logic       branch, jal, jalr, eq, lt, ltu, pc_sel, clr;
  logic [2:0] funct3;

  jump_branch_decoder dut_jump_branch_decoder (
    .i_branch(branch), .i_jal(jal), .i_jalr(jalr), .i_funct3(funct3),
    .i_alu_eq(eq), .i_alu_lt(lt), .i_alu_ltu(ltu), .o_pc_sel(pc_sel), .o_clr(clr)
  );

  // expected branch condition from v0.7 Table 4.15
  function automatic logic expected_cond(input logic [2:0] f3, input logic e,
                                         input logic l, input logic lu);
    case (f3)
      3'b000: return  e;
      3'b001: return ~e;
      3'b100: return  l;
      3'b101: return ~l;
      3'b110: return  lu;
      3'b111: return ~lu;
      default: return 1'b0;
    endcase
  endfunction

  task automatic run_tests();
    // Branches: all funct3 x all flag combinations
    jal = 0; jalr = 0; branch = 1;
    for (int f = 0; f < 8; f++) begin
      for (int fl = 0; fl < 8; fl++) begin
        funct3 = 3'(f); {eq, lt, ltu} = 3'(fl); #1;
        error_count += check($sformatf("branch funct3=%03b flags(eq,lt,ltu)=%03b", f, fl),
                             {pc_sel, clr}, {expected_cond(funct3, eq, lt, ltu), 1'b0});
      end
    end

    // Not a branch: never taken, whatever the flags
    branch = 0;
    for (int f = 0; f < 8; f++) begin
      funct3 = 3'(f); {eq, lt, ltu} = 3'b111; #1;
      error_count += check($sformatf("no branch funct3=%03b", f), {pc_sel, clr}, 2'b00);
    end

    // JAL: always taken, no clear (flags tied to 0 as in EXE)
    {eq, lt, ltu} = 3'b000; funct3 = 3'b000;
    jal = 1; jalr = 0; #1 error_count += check("JAL",  {pc_sel, clr}, 2'b10);
    // JALR: taken and clear bit 0
    jal = 0; jalr = 1; #1 error_count += check("JALR", {pc_sel, clr}, 2'b11);
    report("jump_branch_decoder_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
