`timescale 1ns/1ps
// Clean report demonstration; robustness tests remain in tb_des_verify/core.
// GUI/default: preserve the design after completion; the script runs 1 us.
// +batch is only for automated command-line validation.
module tb_des_demo;
  logic clk = 0, rst = 1, start = 0;
  logic [63:0] plaintext = 0, key = 0, expected_ciphertext = 0;
  logic [63:0] ciphertext;
  logic ready, busy, done;
  logic comparison_valid = 0, comparison_match = 0, all_done = 0;
  integer test_number = 0, elapsed_cycles = 0, passed_tests = 0;
  integer j;
  logic [111:0] expected_round [0:15];
  logic [15:0] round_seen, round_match;
  logic [63:0] ip_state = 0;
  logic ip_seen = 0;
  logic [63:0] accepted_key, accepted_plaintext;
  logic [767:0] round_keys;
  logic [47:0] k1, k2, k3, k4, k5, k6, k7, k8;
  logic [47:0] k9, k10, k11, k12, k13, k14, k15, k16;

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
  assign accepted_key = dut.saved_key;
  assign accepted_plaintext = dut.saved_plaintext;
  assign round_keys = dut.u_core.round_keys;
  assign {k1, k2, k3, k4, k5, k6, k7, k8, k9, k10, k11, k12, k13, k14, k15, k16} = round_keys;
  // Report-only snapshots: the real pipeline continues processing invalid slots.
  // Capture a round output only with its valid bit; keep it visible afterwards.
  genvar g;
  generate for( g = 1; g <= 16; g = g + 1 ) begin : trace_round
    logic valid_now;
    logic [63:0] live_state;
    logic [63:0] state = 0;
    logic [47:0] subkey = 0;
    logic seen = 0, match = 0;
    logic [31:0] left_half, right_half;
    assign valid_now = dut.u_core.valid_round[g];
    assign live_state = {dut.u_core.l[g], dut.u_core.r[g]};
    assign left_half = state[63:32];
    assign right_half = state[31:0];
    assign round_seen[g-1] = seen;
    assign round_match[g-1] = match;
    always @( posedge clk ) begin
      #1; // Read registered data and valid after nonblocking updates.
      if( !rst && valid_now && !seen ) begin
        state = live_state;
        subkey = round_keys[767-(g-1)*48 -: 48];
        seen = 1;
        match = ({subkey, state} === expected_round[g-1]);
        $display("ROUND %0d at %0t: K=%012h L=%08h R=%08h LR=%016h MATCH=%0d",
          g, $time, subkey, state[63:32], state[31:0], state, match);
        if( !match ) $fatal(1, "Demo: round %0d does not match Python model", g);
      end
    end
  end endgenerate

  always @( posedge clk ) begin
    if( !rst && dut.u_core.i_valid && dut.u_core.o_ready ) begin
      #1;
      ip_state = dut.u_core.ip_data; ip_seen = 1;
      $display("AFTER IP: L0=%08h R0=%08h LR0=%016h",
        ip_state[63:32], ip_state[31:0], ip_state);
      if( ip_state !== 64'hCC00CCFFF0AAF0AA ) $fatal(1, "Demo: IP mismatch");
    end
  end
  always #5 clk = ~clk;

  task run_case(input [63:0] p, input [63:0] k, input [63:0] expected);
    begin
      @( negedge clk );
      if( !ready ) $fatal(1, "Demo: wrapper not ready");
      test_number = test_number + 1;
      comparison_valid = 0; comparison_match = 0; elapsed_cycles = 0;
      plaintext = p; key = k; expected_ciphertext = expected; start = 1;
      @( posedge clk );#1;
      if( !busy || done ) $fatal(1, "Demo: start was not accepted");
      $display("");
      $display("CASE %0d START at %0t", test_number, $time);
      $display("  KEY       = %016h", accepted_key);
      $display("  PLAINTEXT = %016h", accepted_plaintext);
      $display("  EXPECTED  = %016h", expected_ciphertext);
      @( negedge clk ); start = 0;
      // The next rising edge loads the 16 registered subkeys.
      @( posedge clk );#1; elapsed_cycles = 1;
      if( $test$plusargs("trace_keys") ) begin
        $display("  Registered round keys (48 bits):");
        for( j = 0; j < 16; j = j + 1 )
          $display("    K%0d = %012h", j + 1, round_keys[767-j*48 -: 48]);
      end
      while( done !== 1'b1 ) begin
        @( posedge clk );#1; elapsed_cycles = elapsed_cycles + 1;
        if( elapsed_cycles > 100 ) $fatal(1, "Demo: completion timeout");
      end
      if( round_seen !== 16'hFFFF || round_match !== 16'hFFFF )
        $fatal(1, "Demo: not all 16 round comparisons passed");
      comparison_valid = 1;
      comparison_match = (ciphertext === expected_ciphertext);
      $display("CASE %0d RESULT at %0t", test_number, $time);
      $display("  CIPHERTEXT = %016h", ciphertext);
      $display("  EXPECTED   = %016h", expected_ciphertext);
      $display("  MATCH      = %0d; start-to-done = %0d clock periods", comparison_match, elapsed_cycles);
      if( !comparison_match ) $fatal(1, "Demo: ciphertext mismatch");
      passed_tests = passed_tests + 1;
      // Keep inputs, ciphertext and comparison flags stable for screenshots.
      repeat( 10 ) @( negedge clk );
    end
  endtask

  initial begin
    $timeformat( - 9, 0, " ns", 12);
    if( $test$plusargs("wave") ) begin
      $dumpfile("sim/des_demo.vcd");$dumpvars(0, tb_des_demo);
    end
    $readmemh("tb/demo_round_expected.mem", expected_round);
    $display("DES demonstration: 64-bit blocks, 64-bit key, HEX, single DES / ECB / no padding");
    repeat( 3 ) @( negedge clk ); rst = 0;
    run_case(64'h0123456789ABCDEF, 64'h133457799BBCDFF1, 64'h85E813540F0AB405);
    all_done = 1;
    $display("PASS tb_des_demo: %0d calculator vector, 16 round states and subkeys match Python model", passed_tests);
    $display("Results and all round snapshots remain visible in Transcript and Wave.");
    if( $test$plusargs("batch") ) $finish;
  end
  initial begin
    #20000;
    if( !all_done ) $fatal(1, "Demo global timeout");
  end
endmodule
