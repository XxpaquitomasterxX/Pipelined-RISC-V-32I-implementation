// =============================================================================
// mem_tb.sv - testbench for mem (Section 8: Tables 8.1, 8.2, 8.4; FR-06, FR-07,
// MR-03, MR-05, OI-03)
// Checks: little-endian 4-byte read, byte / half / word writes write only the
// selected bytes, unaligned accesses, address wrap, mode 11 (no write, high-Z
// read), i_rd = 0 high-Z, write only on the rising edge, $readmemh loading of
// mem_array (one byte per line, VR-07).
// =============================================================================
`timescale 1ns/1ps
module mem_tb #(parameter bit STANDALONE = 1);
  import tb_pkg::*;

  int error_count = 0;

  logic        clk = 1'b0;
  logic [11:0] addr;
  logic        wr, rd;
  logic [1:0]  mode;
  logic [31:0] wdata, rdata;

  always #5 clk = ~clk;

  mem dut_mem (.i_clk(clk), .i_addr(addr), .i_wr(wr), .i_rd(rd), .i_mode(mode),
               .i_wdata(wdata), .o_rdata(rdata));

  task automatic write(input logic [11:0] a, input logic [1:0] m, input logic [31:0] v);
    @(negedge clk); addr = a; mode = m; wdata = v; wr = 1;
    @(posedge clk); #1; wr = 0;
  endtask

  function automatic logic [31:0] read_word(input logic [11:0] a);
    return {dut_mem.mem_array[12'(a + 3)], dut_mem.mem_array[12'(a + 2)],
            dut_mem.mem_array[12'(a + 1)], dut_mem.mem_array[a]};
  endfunction

  task automatic rd_check(input string name, input logic [11:0] a, input logic [31:0] exp);
    addr = a; mode = 2'b10; rd = 1; #1;
    error_count += check(name, rdata, exp);
  endtask

  task automatic run_tests();
    int fd;
    wr = 0; rd = 1; mode = 2'b10; addr = 0; wdata = 0;

    // clear a working area with word writes
    for (int k = 0; k < 32; k++) write(12'(k * 4), 2'b10, 32'h0);
    write(12'hFFC, 2'b10, 32'h0);

    // SW aligned: little-endian byte order
    write(12'h010, 2'b10, 32'h1122_3344);
    rd_check("SW aligned read back", 12'h010, 32'h1122_3344);
    error_count += check("byte 0x010 is LSB", dut_mem.mem_array[12'h010], 8'h44);
    error_count += check("byte 0x013 is MSB", dut_mem.mem_array[12'h013], 8'h11);
    rd_check("unaligned read at 0x011", 12'h011, 32'h0011_2233);

    // SB writes 1 byte only
    write(12'h021, 2'b00, 32'hAABB_CCDD);
    rd_check("SB at 0x021", 12'h020, 32'h0000_DD00);

    // SH unaligned writes 2 bytes only
    write(12'h033, 2'b01, 32'h1234_5678);
    rd_check("SH at 0x033 (low word)",  12'h030, 32'h7800_0000);
    rd_check("SH at 0x033 (high word)", 12'h034, 32'h0000_0056);

    // SW unaligned
    write(12'h041, 2'b10, 32'hDEAD_BEEF);
    rd_check("SW at 0x041 read at 0x041", 12'h041, 32'hDEAD_BEEF);
    rd_check("SW at 0x041 bytes at 0x040", 12'h040, 32'hADBE_EF00);

    // read does not depend on mode 00/01/10 (load_ext masks later)
    addr = 12'h010; mode = 2'b00; #1 error_count += check("read in mode 00 returns 4 bytes", rdata, 32'h1122_3344);
    mode = 2'b01; #1 error_count += check("read in mode 01 returns 4 bytes", rdata, 32'h1122_3344);

    // mode 11: no write, high-Z read
    write(12'h050, 2'b11, 32'hFFFF_FFFF);
    rd_check("mode 11 write ignored", 12'h050, 32'h0);
    addr = 12'h010; mode = 2'b11; #1 error_count += check("mode 11 read high-Z", rdata, {32{1'bz}});

    // read enable
    mode = 2'b10; rd = 0; #1 error_count += check("i_rd = 0 high-Z", rdata, {32{1'bz}});
    rd = 1;

    // write only on the rising edge
    @(negedge clk); addr = 12'h060; mode = 2'b10; wdata = 32'h5A5A_5A5A; wr = 1; #1;
    error_count += check("not written before edge", read_word(12'h060), 32'h0);
    @(posedge clk); #1; wr = 0;
    error_count += check("written at edge", read_word(12'h060), 32'h5A5A_5A5A);

    // address wrap at the top of the 4 KiB space (OI-03)
    write(12'hFFE, 2'b10, 32'hCAFE_BABE);
    rd_check("wrap read at 0xFFE", 12'hFFE, 32'hCAFE_BABE);
    error_count += check("wrap byte 0x000", dut_mem.mem_array[12'h000], 8'hFE);
    error_count += check("wrap byte 0x001", dut_mem.mem_array[12'h001], 8'hCA);

    // $readmemh initialisation (one byte per line, increasing address)
    fd = $fopen("mem_tb_init.hex", "w");
    $fdisplay(fd, "13"); $fdisplay(fd, "05"); $fdisplay(fd, "a0"); $fdisplay(fd, "00");
    $fclose(fd);
    $readmemh("mem_tb_init.hex", dut_mem.mem_array, 0, 3);
    rd_check("$readmemh loaded word", 12'h000, 32'h00A0_0513);

    report("mem_tb", error_count);
  endtask

  initial if (STANDALONE) begin run_tests(); $finish; end
endmodule
