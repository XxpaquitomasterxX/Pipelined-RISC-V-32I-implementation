// =============================================================================
// riscv_mcu_top.sv  (Level 1 - Sections 2.2, 4.1)
// Five-stage pipelined RV32I core. Instantiates and connects every level-2
// module; no logic of its own. Ports: i_clk and i_rst_n only (SR-03).
// Wire names: port name without prefix + stage suffix (_if, _id, _ex, _mem, _wb).
// =============================================================================
`timescale 1ns/1ps
module riscv_mcu_top #(
  parameter int WIDTH  = 32,
  parameter int ADDR_W = 12,
  parameter int IDX_W  = 6
) (
  input  logic i_clk,
  input  logic i_rst_n
);

  // ------------------------------------------------------------------ IF
  logic [WIDTH-1:0] pc_if, pc_plus4_if, pred_target_if;
  logic [31:0]      instr_if;
  logic             pred_taken_if;

  // ------------------------------------------------------------------ IF/ID -> ID
  logic [31:0]      instr_id;
  logic [WIDTH-1:0] pc_id, pc_plus4_id, pred_target_id;
  logic             pred_taken_id;

  // ------------------------------------------------------------------ ID outputs
  logic             reg_write_id, mem_write_id, mem_read_id, alu_src_b_id, jal_id, jalr_id;
  logic [1:0]       wb_sel_id;
  logic [3:0]       alu_ctrl_id;
  logic [2:0]       funct3_id;
  logic [WIDTH-1:0] rs1_data_id, rs2_data_id, imm_id, pc_out_id, pc_plus4_out_id;
  logic [4:0]       rs1_id, rs2_id, rd_id;
  logic             use_rs1_id, use_rs2_id, branch_id;
  logic             id_redirect;
  logic [WIDTH-1:0] id_redirect_pc;
  logic             bp_update;
  logic [WIDTH-1:0] bp_pc, bp_target;
  logic             bp_taken;

  // ------------------------------------------------------------------ ID/EX -> EXE
  logic             reg_write_ex, mem_write_ex, mem_read_ex, alu_src_b_ex, jal_ex, jalr_ex;
  logic [1:0]       wb_sel_ex;
  logic [3:0]       alu_ctrl_ex;
  logic [2:0]       funct3_ex;
  logic [WIDTH-1:0] rs1_data_ex, rs2_data_ex, imm_ex, pc_ex, pc_plus4_ex;
  logic [4:0]       rs1_ex, rs2_ex, rd_ex;

  // ------------------------------------------------------------------ EXE outputs
  logic [WIDTH-1:0] alu_result_ex, store_data_ex, pc_imm_ex, pc_plus4_out_ex;
  logic             reg_write_out_ex, mem_write_out_ex, mem_read_out_ex;
  logic [1:0]       wb_sel_out_ex;
  logic [2:0]       funct3_out_ex;
  logic [4:0]       rd_out_ex;
  logic             exe_redirect;
  logic [WIDTH-1:0] exe_target;

  // ------------------------------------------------------------------ EX/MEM -> MEM
  logic             reg_write_mem, mem_write_mem, mem_read_mem;
  logic [1:0]       wb_sel_mem;
  logic [2:0]       funct3_mem;
  logic [WIDTH-1:0] alu_result_mem, store_data_mem, pc_plus4_mem, pc_imm_mem;
  logic [4:0]       rd_mem;

  // ------------------------------------------------------------------ MEM outputs
  logic [WIDTH-1:0] load_data_mem, mem_fwd_data, alu_result_out_mem, pc_plus4_out_mem, pc_imm_out_mem;
  logic             reg_write_out_mem;
  logic [1:0]       wb_sel_out_mem;
  logic [4:0]       rd_out_mem;

  // ------------------------------------------------------------------ MEM/WB -> WB
  logic             reg_write_wb;
  logic [1:0]       wb_sel_wb;
  logic [WIDTH-1:0] alu_result_wb, load_data_wb, pc_plus4_wb, pc_imm_wb;
  logic [4:0]       rd_wb;

  // ------------------------------------------------------------------ WB outputs
  logic [WIDTH-1:0] wb_data;
  logic             reg_write_out_wb;
  logic [4:0]       rd_out_wb;

  // ------------------------------------------------------------------ control units
  logic       stall, pc_en, if_id_en, if_id_clr, id_ex_clr;
  logic [1:0] fwd_a, fwd_b;
  logic       fwd_br_a, fwd_br_b;

  // ===================================================================== IF
  if_stage #(.WIDTH(WIDTH), .ADDR_W(ADDR_W)) u_if (
    .i_clk           (i_clk),
    .i_rst_n         (i_rst_n),
    .i_pc_en         (pc_en),
    .i_pred_taken    (pred_taken_if),
    .i_pred_target   (pred_target_if),
    .i_id_redirect   (id_redirect),
    .i_id_redirect_pc(id_redirect_pc),
    .i_exe_redirect  (exe_redirect),
    .i_exe_target    (exe_target),
    .o_pc            (pc_if),
    .o_pc_plus4      (pc_plus4_if),
    .o_instr         (instr_if)
  );

  branch_prediction_unit #(.WIDTH(WIDTH), .ADDR_W(ADDR_W), .IDX_W(IDX_W)) u_bpu (
    .i_clk        (i_clk),
    .i_rst_n      (i_rst_n),
    .i_pc_if      (pc_if),
    .o_pred_taken (pred_taken_if),
    .o_pred_target(pred_target_if),
    .i_upd_en     (bp_update),
    .i_upd_pc     (bp_pc),
    .i_upd_taken  (bp_taken),
    .i_upd_target (bp_target)
  );

  // ===================================================================== IF/ID
  if_id_reg #(.WIDTH(WIDTH)) u_if_id (
    .i_clk        (i_clk),
    .i_rst_n      (i_rst_n),
    .i_cen        (if_id_en),
    .i_clr        (if_id_clr),
    .i_instr      (instr_if),
    .i_pc         (pc_if),
    .i_pc_plus4   (pc_plus4_if),
    .i_pred_taken (pred_taken_if),
    .i_pred_target(pred_target_if),
    .o_instr      (instr_id),
    .o_pc         (pc_id),
    .o_pc_plus4   (pc_plus4_id),
    .o_pred_taken (pred_taken_id),
    .o_pred_target(pred_target_id)
  );

  // ===================================================================== ID
  id_stage #(.WIDTH(WIDTH)) u_id (
    .i_clk           (i_clk),
    .i_rst_n         (i_rst_n),
    .i_instr         (instr_id),
    .i_pc            (pc_id),
    .i_pc_plus4      (pc_plus4_id),
    .i_pred_taken    (pred_taken_id),
    .i_pred_target   (pred_target_id),
    .i_wb_reg_write  (reg_write_out_wb),
    .i_wb_rd         (rd_out_wb),
    .i_wb_data       (wb_data),
    .i_fwd_br_a      (fwd_br_a),
    .i_fwd_br_b      (fwd_br_b),
    .i_mem_fwd_data  (mem_fwd_data),
    .i_stall         (stall),
    .i_exe_redirect  (exe_redirect),
    .o_reg_write     (reg_write_id),
    .o_mem_write     (mem_write_id),
    .o_mem_read      (mem_read_id),
    .o_wb_sel        (wb_sel_id),
    .o_alu_ctrl      (alu_ctrl_id),
    .o_alu_src_b     (alu_src_b_id),
    .o_jal           (jal_id),
    .o_jalr          (jalr_id),
    .o_funct3        (funct3_id),
    .o_rs1_data      (rs1_data_id),
    .o_rs2_data      (rs2_data_id),
    .o_imm           (imm_id),
    .o_rs1           (rs1_id),
    .o_rs2           (rs2_id),
    .o_use_rs1       (use_rs1_id),
    .o_use_rs2       (use_rs2_id),
    .o_rd            (rd_id),
    .o_pc            (pc_out_id),
    .o_pc_plus4      (pc_plus4_out_id),
    .o_branch        (branch_id),
    .o_id_redirect   (id_redirect),
    .o_id_redirect_pc(id_redirect_pc),
    .o_bp_update     (bp_update),
    .o_bp_pc         (bp_pc),
    .o_bp_taken      (bp_taken),
    .o_bp_target     (bp_target)
  );

  // ===================================================================== ID/EX
  id_ex_reg #(.WIDTH(WIDTH)) u_id_ex (
    .i_clk      (i_clk),
    .i_rst_n    (i_rst_n),
    .i_cen      (1'b1),
    .i_clr      (id_ex_clr),
    .i_reg_write(reg_write_id),
    .i_wb_sel   (wb_sel_id),
    .i_mem_write(mem_write_id),
    .i_mem_read (mem_read_id),
    .i_alu_ctrl (alu_ctrl_id),
    .i_alu_src_b(alu_src_b_id),
    .i_jal      (jal_id),
    .i_jalr     (jalr_id),
    .i_funct3   (funct3_id),
    .i_rs1_data (rs1_data_id),
    .i_rs2_data (rs2_data_id),
    .i_imm      (imm_id),
    .i_pc       (pc_out_id),
    .i_pc_plus4 (pc_plus4_out_id),
    .i_rs1      (rs1_id),
    .i_rs2      (rs2_id),
    .i_rd       (rd_id),
    .o_reg_write(reg_write_ex),
    .o_wb_sel   (wb_sel_ex),
    .o_mem_write(mem_write_ex),
    .o_mem_read (mem_read_ex),
    .o_alu_ctrl (alu_ctrl_ex),
    .o_alu_src_b(alu_src_b_ex),
    .o_jal      (jal_ex),
    .o_jalr     (jalr_ex),
    .o_funct3   (funct3_ex),
    .o_rs1_data (rs1_data_ex),
    .o_rs2_data (rs2_data_ex),
    .o_imm      (imm_ex),
    .o_pc       (pc_ex),
    .o_pc_plus4 (pc_plus4_ex),
    .o_rs1      (rs1_ex),
    .o_rs2      (rs2_ex),
    .o_rd       (rd_ex)
  );

  // ===================================================================== EXE
  exe_stage #(.WIDTH(WIDTH)) u_exe (
    .i_reg_write   (reg_write_ex),
    .i_mem_write   (mem_write_ex),
    .i_mem_read    (mem_read_ex),
    .i_wb_sel      (wb_sel_ex),
    .i_alu_ctrl    (alu_ctrl_ex),
    .i_alu_src_b   (alu_src_b_ex),
    .i_jal         (jal_ex),
    .i_jalr        (jalr_ex),
    .i_funct3      (funct3_ex),
    .i_rs1_data    (rs1_data_ex),
    .i_rs2_data    (rs2_data_ex),
    .i_imm         (imm_ex),
    .i_pc          (pc_ex),
    .i_pc_plus4    (pc_plus4_ex),
    .i_rd          (rd_ex),
    .i_fwd_a       (fwd_a),
    .i_fwd_b       (fwd_b),
    .i_mem_fwd_data(mem_fwd_data),
    .i_wb_data     (wb_data),
    .o_alu_result  (alu_result_ex),
    .o_store_data  (store_data_ex),
    .o_pc_imm      (pc_imm_ex),
    .o_reg_write   (reg_write_out_ex),
    .o_mem_write   (mem_write_out_ex),
    .o_mem_read    (mem_read_out_ex),
    .o_wb_sel      (wb_sel_out_ex),
    .o_funct3      (funct3_out_ex),
    .o_pc_plus4    (pc_plus4_out_ex),
    .o_rd          (rd_out_ex),
    .o_exe_redirect(exe_redirect),
    .o_exe_target  (exe_target)
  );

  // ===================================================================== EX/MEM
  ex_mem_reg #(.WIDTH(WIDTH)) u_ex_mem (
    .i_clk       (i_clk),
    .i_rst_n     (i_rst_n),
    .i_cen       (1'b1),
    .i_clr       (1'b0),
    .i_reg_write (reg_write_out_ex),
    .i_wb_sel    (wb_sel_out_ex),
    .i_mem_write (mem_write_out_ex),
    .i_mem_read  (mem_read_out_ex),
    .i_funct3    (funct3_out_ex),
    .i_alu_result(alu_result_ex),
    .i_store_data(store_data_ex),
    .i_pc_plus4  (pc_plus4_out_ex),
    .i_pc_imm    (pc_imm_ex),
    .i_rd        (rd_out_ex),
    .o_reg_write (reg_write_mem),
    .o_wb_sel    (wb_sel_mem),
    .o_mem_write (mem_write_mem),
    .o_mem_read  (mem_read_mem),
    .o_funct3    (funct3_mem),
    .o_alu_result(alu_result_mem),
    .o_store_data(store_data_mem),
    .o_pc_plus4  (pc_plus4_mem),
    .o_pc_imm    (pc_imm_mem),
    .o_rd        (rd_mem)
  );

  // ===================================================================== MEM
  mem_stage #(.WIDTH(WIDTH), .ADDR_W(ADDR_W)) u_mem (
    .i_clk         (i_clk),
    .i_reg_write   (reg_write_mem),
    .i_mem_write   (mem_write_mem),
    .i_mem_read    (mem_read_mem),
    .i_wb_sel      (wb_sel_mem),
    .i_funct3      (funct3_mem),
    .i_alu_result  (alu_result_mem),
    .i_store_data  (store_data_mem),
    .i_pc_plus4    (pc_plus4_mem),
    .i_pc_imm      (pc_imm_mem),
    .i_rd          (rd_mem),
    .o_load_data   (load_data_mem),
    .o_mem_fwd_data(mem_fwd_data),
    .o_reg_write   (reg_write_out_mem),
    .o_wb_sel      (wb_sel_out_mem),
    .o_alu_result  (alu_result_out_mem),
    .o_pc_plus4    (pc_plus4_out_mem),
    .o_pc_imm      (pc_imm_out_mem),
    .o_rd          (rd_out_mem)
  );

  // ===================================================================== MEM/WB
  mem_wb_reg #(.WIDTH(WIDTH)) u_mem_wb (
    .i_clk       (i_clk),
    .i_rst_n     (i_rst_n),
    .i_cen       (1'b1),
    .i_clr       (1'b0),
    .i_reg_write (reg_write_out_mem),
    .i_wb_sel    (wb_sel_out_mem),
    .i_alu_result(alu_result_out_mem),
    .i_load_data (load_data_mem),
    .i_pc_plus4  (pc_plus4_out_mem),
    .i_pc_imm    (pc_imm_out_mem),
    .i_rd        (rd_out_mem),
    .o_reg_write (reg_write_wb),
    .o_wb_sel    (wb_sel_wb),
    .o_alu_result(alu_result_wb),
    .o_load_data (load_data_wb),
    .o_pc_plus4  (pc_plus4_wb),
    .o_pc_imm    (pc_imm_wb),
    .o_rd        (rd_wb)
  );

  // ===================================================================== WB
  wb_stage #(.WIDTH(WIDTH)) u_wb (
    .i_reg_write (reg_write_wb),
    .i_wb_sel    (wb_sel_wb),
    .i_alu_result(alu_result_wb),
    .i_load_data (load_data_wb),
    .i_pc_plus4  (pc_plus4_wb),
    .i_pc_imm    (pc_imm_wb),
    .i_rd        (rd_wb),
    .o_wb_data   (wb_data),
    .o_reg_write (reg_write_out_wb),
    .o_rd        (rd_out_wb)
  );

  // ===================================================================== control units
  hazard_unit u_hdu (
    .i_rs1_id      (rs1_id),
    .i_rs2_id      (rs2_id),
    .i_use_rs1_id  (use_rs1_id),
    .i_use_rs2_id  (use_rs2_id),
    .i_branch_id   (branch_id),
    .i_rd_ex       (rd_ex),
    .i_reg_write_ex(reg_write_ex),
    .i_mem_read_ex (mem_read_ex),
    .i_rd_mem      (rd_mem),
    .i_mem_read_mem(mem_read_mem),
    .i_id_redirect (id_redirect),
    .i_exe_redirect(exe_redirect),
    .o_stall       (stall),
    .o_pc_en       (pc_en),
    .o_if_id_en    (if_id_en),
    .o_if_id_clr   (if_id_clr),
    .o_id_ex_clr   (id_ex_clr)
  );

  forwarding_unit u_fwd (
    .i_rs1_ex       (rs1_ex),
    .i_rs2_ex       (rs2_ex),
    .i_rs1_id       (rs1_id),
    .i_rs2_id       (rs2_id),
    .i_rd_mem       (rd_mem),
    .i_reg_write_mem(reg_write_mem),
    .i_rd_wb        (rd_out_wb),
    .i_reg_write_wb (reg_write_out_wb),
    .o_fwd_a        (fwd_a),
    .o_fwd_b        (fwd_b),
    .o_fwd_br_a     (fwd_br_a),
    .o_fwd_br_b     (fwd_br_b)
  );

endmodule
