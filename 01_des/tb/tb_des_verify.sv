`timescale 1ns/1ps
module tb_des_verify;
  logic all_done = 0;
  logic clk = 0, rst = 1, start = 0;
  logic [63:0] plaintext = 0, key = 0;
  logic [63:0] ciphertext;
  logic ready, busy, done;
  integer timeout;
  des_top dut (
    .i_clk        ( clk ),
    .i_rst        ( rst ),
    .i_start      ( start ),
    .i_plaintext  ( plaintext ),
    .i_key        ( key ),
    .o_ciphertext ( ciphertext ),
    .o_ready      ( ready ),
    .o_busy       ( busy ),
    .o_done       ( done )
  );
  always #5 clk = ~clk;
  task run_one(input [63:0] p, input [63:0] k, input [63:0] expected);
    begin
      @( negedge clk );
      if( !ready ) $fatal(1, "Wrapper not ready");
      plaintext = p; key = k; start = 1;
      @( posedge clk );#1;
      if( !busy || done ) $fatal(1, "Start not accepted/old DONE not cleared");
      @( negedge clk ); start = 0; plaintext = ~p; key = ~k;
      // Busy START is ignored; captured operands must survive external changes.
      repeat( 6 ) @( negedge clk );
      start = 1;@( negedge clk ); start = 0;
      timeout = 0;
      while( !done ) begin
        @( negedge clk ); timeout = timeout + 1;
        if( timeout > 90 ) $fatal(1, "Wrapper completion timeout");
      end
      if( ciphertext !== expected || busy || !ready ) $fatal(1, "Wrapper got=%h expected=%h", ciphertext, expected);
      repeat( 3 ) begin @( negedge clk ); if( !done || ciphertext !== expected ) $fatal(1, "DONE/result not sticky"); end
    end
  endtask
  initial begin
    if( $test$plusargs("wave") ) begin $dumpfile("sim/des_top.vcd");$dumpvars(0, tb_des_verify); end
    repeat( 3 ) @( negedge clk ); rst = 0;
    run_one(64'h0123456789ABCDEF, 64'h133457799BBCDFF1, 64'h85E813540F0AB405);
    run_one(64'h0000000000000000, 64'h0000000000000000, 64'h8CA64DE9C1B123A7);
    run_one(64'hFFFFFFFFFFFFFFFF, 64'hFFFFFFFFFFFFFFFF, 64'h7359B2163E4EDC58);
    @( negedge clk ); rst = 1;
    @( posedge clk );#1;
    if( done || busy || ciphertext !== 64'd0 ) $fatal(1, "Wrapper reset failed");
    all_done = 1;
    $display("PASS tb_des_verify: 3 known answers, operand capture, busy START, sticky DONE/result, reset");
    all_done = 1;
    if( $test$plusargs("batch") ) $finish;
  end
  initial begin #10000; if( !all_done )$fatal(1, "Global timeout"); end
endmodule
