// =============================================================================
// load_ext_tb.sv - testbench for load_ext (Section 8.6, Table 8.5)
// Each load type with the sign bit set and clear.
// =============================================================================
`timescale 1ns/1ps
module load_ext_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;
  logic [31:0] rdata, ldata;
  logic [2:0]  funct3;

  load_ext dut_load_ext (.i_rdata(rdata), .i_funct3(funct3), .o_load_data(ldata));

  task automatic t(input string name, input logic [2:0] f3, input logic [31:0] r,
                   input logic [31:0] exp);
    funct3 = f3; rdata = r; #1;
    error_count += check(name, ldata, exp);
  endtask

  task automatic run_tests();
    t("LB  sign 1", 3'b000, 32'h1234_5680, 32'hFFFF_FF80);
    t("LB  sign 0", 3'b000, 32'h1234_567F, 32'h0000_007F);
    t("LH  sign 1", 3'b001, 32'h1234_8001, 32'hFFFF_8001);
    t("LH  sign 0", 3'b001, 32'h1234_7FFF, 32'h0000_7FFF);
    t("LW",         3'b010, 32'h8765_4321, 32'h8765_4321);
    t("LBU sign 1", 3'b100, 32'h1234_5680, 32'h0000_0080);
    t("LBU sign 0", 3'b100, 32'h1234_567F, 32'h0000_007F);
    t("LHU sign 1", 3'b101, 32'h1234_8001, 32'h0000_8001);
    t("LHU sign 0", 3'b101, 32'h1234_7FFF, 32'h0000_7FFF);
    t("other (011) passes word", 3'b011, 32'hA5A5_5A5A, 32'hA5A5_5A5A);
    report("load_ext_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
