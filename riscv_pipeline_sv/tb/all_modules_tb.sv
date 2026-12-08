// =============================================================================
// all_modules_tb.sv - top-level regression testbench (VR-06)
// Instantiates every module testbench with STANDALONE = 0, runs their
// run_tests() tasks concurrently inside fork ... join, adds up the error
// counts and prints one overall PASS / FAIL.
// =============================================================================
`timescale 1ns/1ps
module all_modules_tb;

  localparam int NUM_TB = 31;   // number of testbenches below

  register_tb #(.STANDALONE(0)) u_register ();
  adder_tb #(.STANDALONE(0))   u_adder ();
  mux_tb #(.STANDALONE(0))     u_mux ();
  regfile_tb #(.STANDALONE(0)) u_regfile ();
  imm_gen_tb #(.STANDALONE(0)) u_imm_gen ();
  main_decoder_tb #(.STANDALONE(0)) u_main_decoder ();
  alu_decoder_tb #(.STANDALONE(0)) u_alu_decoder ();
  alu_tb #(.STANDALONE(0))     u_alu ();
  branch_cmp_tb #(.STANDALONE(0)) u_branch_cmp ();
  jump_branch_decoder_tb #(.STANDALONE(0)) u_jump_branch_decoder ();
  lsb_clear_tb #(.STANDALONE(0)) u_lsb_clear ();
  mem_tb #(.STANDALONE(0))     u_mem ();
  byte_selector_tb #(.STANDALONE(0)) u_byte_selector ();
  load_ext_tb #(.STANDALONE(0)) u_load_ext ();
  next_pc_ctrl_tb #(.STANDALONE(0)) u_next_pc_ctrl ();
  branch_check_tb #(.STANDALONE(0)) u_branch_check ();
  bht_tb #(.STANDALONE(0))     u_bht ();
  btb_tb #(.STANDALONE(0))     u_btb ();
  if_stage_tb #(.STANDALONE(0)) u_if_stage ();
  if_id_reg_tb #(.STANDALONE(0)) u_if_id_reg ();
  id_stage_tb #(.STANDALONE(0)) u_id_stage ();
  id_ex_reg_tb #(.STANDALONE(0)) u_id_ex_reg ();
  exe_stage_tb #(.STANDALONE(0)) u_exe_stage ();
  ex_mem_reg_tb #(.STANDALONE(0)) u_ex_mem_reg ();
  mem_stage_tb #(.STANDALONE(0)) u_mem_stage ();
  mem_wb_reg_tb #(.STANDALONE(0)) u_mem_wb_reg ();
  wb_stage_tb #(.STANDALONE(0)) u_wb_stage ();
  hazard_unit_tb #(.STANDALONE(0)) u_hazard_unit ();
  forwarding_unit_tb #(.STANDALONE(0)) u_forwarding_unit ();
  branch_prediction_unit_tb #(.STANDALONE(0)) u_branch_prediction_unit ();
  riscv_mcu_top_tb #(.STANDALONE(0)) u_riscv_mcu_top ();

  int total_errors;

  initial begin
    $display("==== Running all module testbenches concurrently ====");
    fork
      u_register.run_tests();
      u_adder.run_tests();
      u_mux.run_tests();
      u_regfile.run_tests();
      u_imm_gen.run_tests();
      u_main_decoder.run_tests();
      u_alu_decoder.run_tests();
      u_alu.run_tests();
      u_branch_cmp.run_tests();
      u_jump_branch_decoder.run_tests();
      u_lsb_clear.run_tests();
      u_mem.run_tests();
      u_byte_selector.run_tests();
      u_load_ext.run_tests();
      u_next_pc_ctrl.run_tests();
      u_branch_check.run_tests();
      u_bht.run_tests();
      u_btb.run_tests();
      u_if_stage.run_tests();
      u_if_id_reg.run_tests();
      u_id_stage.run_tests();
      u_id_ex_reg.run_tests();
      u_exe_stage.run_tests();
      u_ex_mem_reg.run_tests();
      u_mem_stage.run_tests();
      u_mem_wb_reg.run_tests();
      u_wb_stage.run_tests();
      u_hazard_unit.run_tests();
      u_forwarding_unit.run_tests();
      u_branch_prediction_unit.run_tests();
      u_riscv_mcu_top.run_tests();
    join
    total_errors = 0
      + u_register.error_count
      + u_adder.error_count
      + u_mux.error_count
      + u_regfile.error_count
      + u_imm_gen.error_count
      + u_main_decoder.error_count
      + u_alu_decoder.error_count
      + u_alu.error_count
      + u_branch_cmp.error_count
      + u_jump_branch_decoder.error_count
      + u_lsb_clear.error_count
      + u_mem.error_count
      + u_byte_selector.error_count
      + u_load_ext.error_count
      + u_next_pc_ctrl.error_count
      + u_branch_check.error_count
      + u_bht.error_count
      + u_btb.error_count
      + u_if_stage.error_count
      + u_if_id_reg.error_count
      + u_id_stage.error_count
      + u_id_ex_reg.error_count
      + u_exe_stage.error_count
      + u_ex_mem_reg.error_count
      + u_mem_stage.error_count
      + u_mem_wb_reg.error_count
      + u_wb_stage.error_count
      + u_hazard_unit.error_count
      + u_forwarding_unit.error_count
      + u_branch_prediction_unit.error_count
      + u_riscv_mcu_top.error_count
      ;
    $display("=====================================================");
    if (total_errors == 0) $display("OVERALL RESULT: PASS (%0d testbenches)", NUM_TB);
    else                   $display("OVERALL RESULT: FAIL (%0d errors)", total_errors);
    $display("=====================================================");
    $finish;
  end

endmodule
