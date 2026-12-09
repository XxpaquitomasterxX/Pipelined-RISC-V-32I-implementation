// =============================================================================
// if_stage_tb.sv - testbench for if_stage (Sections 4.2.1, 4.4.1; Table 4.9;
// PR-04; TR-03; VR-02; OI-07)
// The instruction memory is loaded with $readmemh (one byte per line).
// =============================================================================
`timescale 1ns/1ps
module if_stage_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;

  logic        clk = 1'b0;
  logic        rst_n;
  logic        pc_en, pred_taken, id_redirect, exe_redirect;
  logic [31:0] pred_target, id_redirect_pc, exe_target;
  logic [31:0] pc, pc_plus4, instr;
  logic [7:0]  image [0:4095];   // testbench copy of the program image

  always #5 clk = ~clk;

  if_stage dut_if_stage (
    .i_clk(clk), .i_rst_n(rst_n), .i_pc_en(pc_en),
    .i_pred_taken(pred_taken), .i_pred_target(pred_target),
    .i_id_redirect(id_redirect), .i_id_redirect_pc(id_redirect_pc),
    .i_exe_redirect(exe_redirect), .i_exe_target(exe_target),
    .o_pc(pc), .o_pc_plus4(pc_plus4), .o_instr(instr)
  );

  function automatic logic [31:0] word_at(input logic [31:0] a);
    return {image[12'(a + 3)], image[12'(a + 2)], image[12'(a + 1)], image[12'(a)]};
  endfunction

  task automatic expect_pc(input string name, input logic [31:0] exp_pc);
    error_count += check({name, ": pc"},       pc,       exp_pc);
    error_count += check({name, ": pc_plus4"}, pc_plus4, exp_pc + 32'd4);
    error_count += check({name, ": instr"},    instr,    word_at(exp_pc));
  endtask

  // Inputs change between edges (called just after an edge or at a negedge)
  task automatic step(input logic en, input logic pt, input logic idr, input logic exr);
    pc_en = en; pred_taken = pt; id_redirect = idr; exe_redirect = exr;
    @(posedge clk); #1;
  endtask

  task automatic run_tests();
    int fd;
    // program image: byte k = k * 7 + 1 (any pattern, just distinct)
    fd = $fopen("if_stage_tb_prog.hex", "w");
    for (int k = 0; k < 4096; k++) begin
      image[k] = 8'(k * 7 + 1);
      $fdisplay(fd, "%02h", image[k]);
    end
    $fclose(fd);
    $readmemh("if_stage_tb_prog.hex", dut_if_stage.u_imem.mem_array);

    pc_en = 1; pred_taken = 0; id_redirect = 0; exe_redirect = 0;
    pred_target = 32'h0000_0040; id_redirect_pc = 32'h0000_0080; exe_target = 32'h0000_0100;
    rst_n = 1; #1 rst_n = 0; #2;
    expect_pc("reset (PC = 0)", 32'h0);
    @(negedge clk); rst_n = 1;

    step(1, 0, 0, 0); expect_pc("sequential PC+4", 32'h4);
    step(1, 0, 0, 0); expect_pc("sequential PC+4 again", 32'h8);
    step(0, 0, 0, 0); expect_pc("pc_en = 0 holds PC", 32'h8);
    step(1, 1, 0, 0); expect_pc("prediction -> pred_target", 32'h40);
    step(1, 1, 1, 0); expect_pc("ID redirect beats prediction", 32'h80);
    step(1, 1, 1, 1); expect_pc("EXE redirect beats ID and prediction", 32'h100);
    step(1, 0, 1, 0); expect_pc("ID redirect alone", 32'h80);
    step(1, 0, 0, 1); expect_pc("EXE redirect alone", 32'h100);
    exe_target = 32'h0000_0102;
    step(1, 0, 0, 1); expect_pc("misaligned fetch from byte address (OI-07)", 32'h102);
    pred_target = 32'h0000_0FFC;
    step(1, 1, 0, 0); expect_pc("fetch at 0xFFC", 32'hFFC);
    step(1, 0, 0, 0); expect_pc("PC 0x1000 wraps memory address", 32'h1000);

    #2 rst_n = 0; #1;
    expect_pc("async reset", 32'h0);
    rst_n = 1;
    report("if_stage_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
