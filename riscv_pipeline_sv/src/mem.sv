// =============================================================================
// mem.sv  (Level 4, Reused from v0.7 - Section 8)
// Byte-addressable DEPTH-byte memory with a 32-bit little-endian interface.
// Combinational read, write on the rising edge of i_clk. Instantiated twice:
// instruction memory (u_imem) and data memory (u_dmem) (SR-06).
// i_mode: 00 = 1 byte, 01 = 2 bytes, 10 = 4 bytes, 11 = not allowed
// (no write, read output high-Z). i_rd = 0 also gives a high-Z read.
// Unaligned accesses are supported; addresses wrap inside DEPTH (OI-03).
// No reset and no initialization logic (OI-04); the testbench uses $readmemh
// on mem_array.
// =============================================================================
`timescale 1ns/1ps
module mem
  import riscv_pkg::*;
#(
  parameter int ADDR_W = 12,
  parameter int DEPTH  = 4096    // 2**ADDR_W
) (
  input  logic              i_clk,
  input  logic [ADDR_W-1:0] i_addr,
  input  logic              i_wr,
  input  logic              i_rd,
  input  logic [1:0]        i_mode,
  input  logic [31:0]       i_wdata,
  output logic [31:0]       o_rdata
);

  logic [7:0] mem_array [0:DEPTH-1];

  // Byte addresses of the access (wrap modulo 2**ADDR_W)
  logic [ADDR_W-1:0] a0, a1, a2, a3;
  assign a0 = i_addr;
  assign a1 = i_addr + ADDR_W'(1);
  assign a2 = i_addr + ADDR_W'(2);
  assign a3 = i_addr + ADDR_W'(3);

  // Write: only the bytes selected by i_mode
  always_ff @(posedge i_clk) begin
    if (i_wr) begin
      case (i_mode)
        MODE_BYTE: begin
          mem_array[a0] <= i_wdata[7:0];
        end
        MODE_HALF: begin
          mem_array[a0] <= i_wdata[7:0];
          mem_array[a1] <= i_wdata[15:8];
        end
        MODE_WORD: begin
          mem_array[a0] <= i_wdata[7:0];
          mem_array[a1] <= i_wdata[15:8];
          mem_array[a2] <= i_wdata[23:16];
          mem_array[a3] <= i_wdata[31:24];
        end
        default: ;   // mode 11: ignored (MR-05)
      endcase
    end
  end

  // Read: four bytes starting at i_addr, little-endian
  assign o_rdata = (i_rd && (i_mode != MODE_NONE))
                 ? {mem_array[a3], mem_array[a2], mem_array[a1], mem_array[a0]}
                 : 32'bz;

endmodule
