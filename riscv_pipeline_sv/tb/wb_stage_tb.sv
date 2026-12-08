// =============================================================================
// wb_stage_tb.sv - testbench for wb_stage (Sections 4.2.5, 4.4.5; D-05, SR-09)
// =============================================================================
`timescale 1ns/1ps
module wb_stage_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;
  logic        reg_write, o_reg_write;
  logic [1:0]  wb_sel;
  logic [31:0] alu_result, load_data, pc_plus4, pc_imm, wb_data;
  logic [4:0]  rd, o_rd;

  wb_stage dut_wb_stage (
    .i_reg_write(reg_write), .i_wb_sel(wb_sel), .i_alu_result(alu_result), .i_load_data(load_data),
    .i_pc_plus4(pc_plus4), .i_pc_imm(pc_imm), .i_rd(rd),
    .o_wb_data(wb_data), .o_reg_write(o_reg_write), .o_rd(o_rd)
  );

  task automatic run_tests();
    alu_result = 32'hA; load_data = 32'hB; pc_plus4 = 32'hC; pc_imm = 32'hD; reg_write = 1; rd = 5'd17;
    wb_sel = 2'b00; #1 error_count += check("00 -> ALU result", wb_data, 32'hA);
    wb_sel = 2'b01; #1 error_count += check("01 -> load data",  wb_data, 32'hB);
    wb_sel = 2'b10; #1 error_count += check("10 -> PC+4",       wb_data, 32'hC);
    wb_sel = 2'b11; #1 error_count += check("11 -> PC+imm",     wb_data, 32'hD);
    error_count += check("pass reg_write, rd", {o_reg_write, o_rd}, {1'b1, 5'd17});
    reg_write = 0; rd = 5'd0; #1;
    error_count += check("pass reg_write=0, rd=0", {o_reg_write, o_rd}, {1'b0, 5'd0});
    report("wb_stage_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
