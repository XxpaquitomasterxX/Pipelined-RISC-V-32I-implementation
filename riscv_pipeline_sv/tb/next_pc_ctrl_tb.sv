// =============================================================================
// next_pc_ctrl_tb.sv - testbench for next_pc_ctrl (Table 4.13, PR-04)
// 11 if exe_redirect; else 10 if id_redirect; else 01 if pred_taken; else 00.
// =============================================================================
`timescale 1ns/1ps
module next_pc_ctrl_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;
  logic       exe_r, id_r, pred;
  logic [1:0] sel;

  next_pc_ctrl dut_next_pc_ctrl (.i_exe_redirect(exe_r), .i_id_redirect(id_r),
                                 .i_pred_taken(pred), .o_npc_sel(sel));

  task automatic run_tests();
    logic [1:0] exp;
    for (int k = 0; k < 8; k++) begin
      {exe_r, id_r, pred} = 3'(k); #1;
      exp = exe_r ? 2'b11 : (id_r ? 2'b10 : (pred ? 2'b01 : 2'b00));
      error_count += check($sformatf("exe=%b id=%b pred=%b", exe_r, id_r, pred), sel, exp);
    end
    report("next_pc_ctrl_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
