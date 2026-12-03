`timescale 1ns/1ps
module tb_rom;
  logic all_done = 0;
  logic clk = 0, ce = 1;
  logic [5:0] addr = 0;
  logic [31:0] value;
  logic [31:0] expected [0:63];
  logic [31:0] held;
  integer a;
  always #5 clk = ~clk;
  sbox1_rom s1(clk, ce, addr, value[31:28]);
  sbox2_rom s2(clk, ce, addr, value[27:24]);
  sbox3_rom s3(clk, ce, addr, value[23:20]);
  sbox4_rom s4(clk, ce, addr, value[19:16]);
  sbox5_rom s5(clk, ce, addr, value[15:12]);
  sbox6_rom s6(clk, ce, addr, value[11:8]);
  sbox7_rom s7(clk, ce, addr, value[7:4]);
  sbox8_rom s8(clk, ce, addr, value[3:0]);
  initial begin
    $readmemh("tb/rom_expected.mem", expected);
    for( a = 0; a < 64; a = a + 1 ) begin
      @( negedge clk ); addr = a;
      @( posedge clk );#1;
      if( value !== expected[a] )
        $fatal(1, "ROM address %0d got=%h expected=%h", a, value, expected[a]);
    end
    held = value;
    @( negedge clk ); ce = 0; addr = 0;
    repeat( 3 ) begin
      @( posedge clk );#1;
      if( value !== held )
        $fatal(1, "ROM output changed with CE=0");
    end
    all_done = 1;
    $display("PASS tb_rom: 512 table entries and CE hold");
    all_done = 1;
    if( $test$plusargs("batch") ) $finish;
  end
endmodule
