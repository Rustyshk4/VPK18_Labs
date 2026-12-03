`timescale 1ns/1ps
module tb_des_avalon_demo;
  logic clk = 0, rst = 1, all_done = 0;
  always #5 clk = ~clk;
  avalon_mm_intf avalon();
  logic irq;
  logic [63:0] key = 64'h133457799bbcdff1;
  logic [63:0] plaintext = 64'h0123456789abcdef;
  logic [63:0] expected = 64'h85e813540f0ab405;
  logic [63:0] ciphertext = 0;
  logic match = 0;
  logic [31:0] lo, hi, status;
  integer checks = 0, phase = 0, n;
  des_regmap_wrapper dut (
    .i_clk     ( clk ),
    .i_rst     ( rst ),
    .io_avalon ( avalon ),
    .o_irq     ( irq )
  );
  task check(input logic condition, input string message);
    if( condition !== 1'b1 ) $fatal(1, "FAIL: %s", message);
    checks++;
  endtask
  initial begin
    avalon.read = 0;
    avalon.write = 0;
    avalon.address = 0;
    avalon.writedata = 0;
    avalon.byteenable = 4'hf;
  end
  `include "avalon_bfm.svh"
  initial begin
    repeat( 3 ) @( negedge clk ); rst = 0;
    $display("ONE BLOCK DEMO: full Avalon -> RAM -> DES -> FIFO -> Avalon");
    $display("DES / ECB / no padding / HEX");
    $display("KEY=%016h PLAINTEXT=%016h EXPECTED=%016h", key, plaintext, expected);
    phase = 1; bus_write(4, 1, 1);
    phase = 2; bus_write(16'h18, key[31:0], 15); bus_write(16'h1c, key[63:32], 15);
    bus_write(16'h20, 1, 15); bus_write(16'h14, 1, 1);
    bus_write(16'h1000, plaintext[31:0], 15); bus_write(16'h1004, plaintext[63:32], 15);
    phase = 3; bus_write(4, 0, 1); bus_read(16'h0c, status); check(status[0], "READY before START");
    phase = 4; bus_write(8, 1, 1);
    n = 0;
    while( !irq ) begin @( negedge clk ); n++; if( n > 1000 )$fatal(1, "IRQ timeout"); end
    bus_read(16'h0c, status); check(status[2] && status[3] && !status[1], "DONE and result available");
    phase = 5; bus_read(16'h24, lo); bus_read(16'h28, hi);
    ciphertext = {hi, lo}; match = (ciphertext === expected); check(match, "ciphertext equals calculator vector");
    bus_read(16'h0c, status); check(status == 5, "READY and DONE after result drain");
    phase = 6; all_done = 1;
    $display("CIPHERTEXT=%016h EXPECTED=%016h MATCH=%0d", ciphertext, expected, match);
    $display("PASS tb_des_avalon_demo: one word written/read only through Avalon; %0d checks", checks);
    $display("GUI stays open; Wave and Transcript preserved. No text log files.");
    if( $test$plusargs("batch") ) $finish;
  end
  initial begin #20000; if( !all_done )$fatal(1, "Demo timeout"); end
endmodule
