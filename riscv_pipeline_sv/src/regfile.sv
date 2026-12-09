// =============================================================================
// regfile.sv  (Level 4, Modified - Sections 4.5.3 and 8.9)
// N x WIDTH register file, two combinational read ports with write-to-read
// bypass (D-06), one write port written on the rising edge, x0 hardwired to 0,
// asynchronous reset to 0, read enable i_rs_rd (high-Z when 0).
// Storage is internal (SR-13 exception), array name "regs" (Table 7.2).
// =============================================================================
`timescale 1ns/1ps
module regfile #(
  parameter int WIDTH = 32,
  parameter int N     = 32,
  parameter int SIZE  = 5
) (
  input  logic             i_clk,
  input  logic             i_rst_n,
  input  logic [SIZE-1:0]  i_rs1,
  input  logic [SIZE-1:0]  i_rs2,
  input  logic [SIZE-1:0]  i_rd,
  input  logic             i_rs_rd,
  input  logic             i_rd_wr,
  input  logic [WIDTH-1:0] i_w_data,
  output logic [WIDTH-1:0] o_rdata1,
  output logic [WIDTH-1:0] o_rdata2
);

  logic [WIDTH-1:0] regs [0:N-1];
  logic [WIDTH-1:0] rdata1;
  logic [WIDTH-1:0] rdata2;

  // Write port: x0 is never written (FR-05)
  always_ff @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
      for (int k = 0; k < N; k++) regs[k] <= '0;
    end else if (i_rd_wr && (i_rd != '0)) begin
      regs[i_rd] <= i_w_data;
    end
  end

  // Read ports with internal bypass (HR-05)
  always_comb begin
    rdata1 = (i_rd_wr && (i_rd != '0) && (i_rd == i_rs1)) ? i_w_data : regs[i_rs1];
    rdata2 = (i_rd_wr && (i_rd != '0) && (i_rd == i_rs2)) ? i_w_data : regs[i_rs2];
  end

  assign o_rdata1 = i_rs_rd ? rdata1 : {WIDTH{1'bz}};
  assign o_rdata2 = i_rs_rd ? rdata2 : {WIDTH{1'bz}};

endmodule
