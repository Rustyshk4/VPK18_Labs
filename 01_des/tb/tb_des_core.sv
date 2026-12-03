`timescale 1ns/1ps
module tb_des_core;
  logic all_done = 0;
  logic clk = 0, rst = 1, key_load = 0, in_valid = 0, out_ready = 1;
  logic [63:0] key = 0, in_data = 0;
  logic key_load_ready, key_ready, in_ready, out_valid, busy;
  logic [63:0] out_data;
  logic [63:0] keys[0:1023], plain[0:1023], cipher[0:1023];
  integer fd, n, rc, batch, sent, received, cycles, total_received = 0;
  integer random_state = 32'h5eed2026;
  integer random_value;
  integer latency_edges;
  logic held_valid;
  logic [63:0] held_data;
  des_core dut (
    .i_clk            ( clk ),
    .i_rst            ( rst ),
    .i_key            ( key ),
    .i_key_load       ( key_load ),
    .o_key_load_ready ( key_load_ready ),
    .o_key_ready      ( key_ready ),
    .i_data           ( in_data ),
    .i_valid          ( in_valid ),
    .o_ready          ( in_ready ),
    .o_data           ( out_data ),
    .o_valid          ( out_valid ),
    .i_ready          ( out_ready ),
    .o_busy           ( busy )
  );
  always #5 clk = ~clk;
  initial begin
    if( $test$plusargs("wave") ) begin
      $dumpfile("sim/des_core.vcd");$dumpvars(0, tb_des_core);
    end
    fd = $fopen("tb/vectors.txt", "r");
    if( fd == 0 ) $fatal(1, "Cannot open tb/vectors.txt");
    for( n = 0; n < 1024; n = n + 1 ) begin
      rc = $fscanf(fd, "%h %h %h\n", keys[n], plain[n], cipher[n]);
      if( rc != 3 ) $fatal(1, "Malformed vector %0d", n);
    end
    $fclose(fd);
    repeat( 3 ) @( negedge clk );
    rst = 0; in_valid = 1; in_data = plain[0];
    repeat( 3 ) begin
      @( posedge clk );#1;
      if( in_ready || out_valid || busy ) $fatal(1, "Input accepted before key initialization");
    end
    @( negedge clk ); in_valid = 0;
    // 8 keys, 128 blocks each. Batch 0 tests one-block-per-clock throughput.
    // Other batches add deterministic bubbles, output stalls and busy-key reload attempts.
    for( batch = 0; batch < 8; batch = batch + 1 ) begin
      @( negedge clk ); key = keys[batch*128]; key_load = 1; in_valid = 1;
      #1;
      if( !key_load_ready || in_ready ) $fatal(1, "Key load must have priority over input");
      @( posedge clk );#1;
      if( !key_ready ) $fatal(1, "Key ready missing after accepted load");
      @( negedge clk ); key_load = 0; in_valid = 0;
      sent = 0; received = 0; cycles = 0; held_valid = 0;
      while( received < 128 ) begin
        if( sent < 128 ) begin
          // Keep valid/data stable until accepted. Only insert bubbles after transfer.
          if( !in_valid ) begin
            random_value = $random(random_state) & 32'h7fffffff;
            in_valid = (batch == 0) || ((random_value % 4) != 0);
            in_data = plain[batch*128+sent];
          end
        end else in_valid = 0;
        random_value = $random(random_state) & 32'h7fffffff;
        out_ready = (batch == 0) || ((random_value % 3) != 0);
        if( batch != 0 && cycles >= 70 && cycles < 95 )
          out_ready = 0;
        // External key changes and rejected loads must not alter active subkeys.
        key = 64'hBAD0BAD0BAD0BAD0;
        key_load = (batch != 0) && (sent > 0) && (sent < 128) && (cycles % 17 == 0) && busy;
        @( posedge clk );
        if( held_valid && (out_valid !== 1'b1 || out_data !== held_data) ) $fatal(1, "Output changed under backpressure");
        if( key_load && key_load_ready ) $fatal(1, "Unexpected reload accepted while busy");
        if( in_valid && in_ready ) begin sent = sent + 1; in_valid <= 0; end
        if( out_valid && out_ready ) begin
          if( received >= sent ) $fatal(1, "Output appeared without input");
          if( out_data !== cipher[batch*128+received] ) $fatal(1, "Vector %0d got=%h expected=%h", batch * 128 + received, out_data, cipher[batch*128+received]);
          if( batch == 0 && cycles != 64 + received ) $fatal(1, "Latency/throughput cycle %0d expected %0d", cycles, 64 + received);
          received = received + 1; total_received = total_received + 1;
        end
        held_valid = out_valid && !out_ready; held_data = out_data;
        cycles = cycles + 1;
        if( cycles > 3000 ) $fatal(1, "Timeout batch %0d", batch);
        @( negedge clk );
      end
      key_load = 0; in_valid = 0; out_ready = 1;
      @( posedge clk );#1;
      if( busy || out_valid ) $fatal(1, "Pipeline did not drain");
    end
    // Reset aborts an in-flight block and clears key readiness even during a stall.
    @( negedge clk ); in_valid = 1; in_data = plain[1023];
    @( posedge clk );
    @( negedge clk ); in_valid = 0; out_ready = 0;
    repeat( 65 ) @( negedge clk );
    if( !out_valid || in_ready ) $fatal(1, "Expected full output stall before reset");
    rst = 1;
    @( posedge clk );#1;
    if( out_valid || busy || key_ready ) $fatal(1, "Reset did not flush pipeline");
    @( negedge clk ); rst = 0; out_ready = 1;
    repeat( 70 ) begin
      @( posedge clk );#1;
      if( out_valid || in_ready ) $fatal(1, "Stale output/input readiness after reset");
    end
    // A new key and block must work immediately after recovery from reset.
    @( negedge clk ); key = keys[0]; key_load = 1;
    @( negedge clk ); key_load = 0; in_valid = 1; in_data = plain[0];
    @( posedge clk );
    @( negedge clk ); in_valid = 0;
    latency_edges = 0;
    while( !out_valid ) begin @( negedge clk ); latency_edges = latency_edges + 1; if( latency_edges > 70 )$fatal(1, "Recovery timeout"); end
    if( out_data !== cipher[0] ) $fatal(1, "Recovery result mismatch");
    all_done = 1;
    $display("PASS tb_des_core: %0d stream vectors, 64-stage latency, stalls, rejected reloads, reset and recovery", total_received);
    all_done = 1;
    if( $test$plusargs("batch") ) $finish;
  end
  initial begin #2000000; if( !all_done )$fatal(1, "Global timeout"); end
endmodule
