`timescale 1ns/1ps
// Real DES core + packet controller. RAM reader and FIFO are handshake drivers.
// This test does not implement Avalon, physical RAM, FIFO or result-half access.
module tb_des_packet_ctrl;
  logic clk = 0, rst = 1, start_req = 0;
  always #5 clk = ~clk;
  logic [63:0] key_config = 64'h133457799BBCDFF1;
  logic [31:0] count_config = 3;
  logic fifo_empty = 1, result_hi_pending = 0, config_write = 0, irq_enable = 0;
  logic ready, busy, done, irq, start_accept, key_load, input_enable;
  logic [63:0] packet_key;
  logic [31:0] packet_count, input_count, output_count;
  logic [2:0] error_set;
  logic key_load_ready, key_ready, core_ready, core_valid, core_busy;
  logic input_accept, output_accept;
  logic source_allowed = 1, force_stall = 0;
  logic out_ready;
  logic in_valid;
  logic [63:0] in_data;
  logic [63:0] out_data;
  logic [63:0] expected[0:5];
  integer source_index = 0, result_index = 0, key_index = 0, checks = 0, cycle = 0;
  logic all_done = 0;
  logic [8*12-1:0] state_name;

  always_comb begin
    case( ctrl.state )
      0:state_name = "IDLE";
      1:state_name = "LOAD_KEY";
      2:state_name = "RUN";
      3:state_name = "DRAIN";
      4:state_name = "DONE";
      default: state_name = "UNKNOWN";
    endcase
  end
  assign in_valid = input_enable && source_allowed;
  assign input_accept = in_valid && core_ready;
  assign out_ready = !force_stall && (cycle % 11 != 0) && (cycle % 11 != 1);
  assign output_accept = core_valid && out_ready;

  always_comb begin
    case( source_index )
      0:in_data = 64'h0123456789ABCDEF;
      1:in_data = 64'h0000000000000000;
      2:in_data = 64'hFFFFFFFFFFFFFFFF;
      default: in_data = 0;
    endcase
  end
  des_packet_ctrl #(
    .MEM_DEPTH ( 256 )
  ) ctrl (
    .i_clk                  ( clk ),
    .i_rst                  ( rst ),
    .i_start_req            ( start_req ),
    .i_key_config           ( key_config ),
    .i_count_config         ( count_config ),
    .i_fifo_empty           ( fifo_empty ),
    .i_result_hi_pending    ( result_hi_pending ),
    .i_key_load_ready       ( key_load_ready ),
    .i_key_ready            ( key_ready ),
    .i_input_accept         ( input_accept ),
    .i_output_accept        ( output_accept ),
    .i_config_write_attempt ( config_write ),
    .i_irq_enable           ( irq_enable ),
    .o_ready                ( ready ),
    .o_busy                 ( busy ),
    .o_done                 ( done ),
    .o_irq                  ( irq ),
    .o_start_accept         ( start_accept ),
    .o_key_load             ( key_load ),
    .o_input_enable         ( input_enable ),
    .o_packet_key           ( packet_key ),
    .o_packet_count         ( packet_count ),
    .o_input_count          ( input_count ),
    .o_output_count         ( output_count ),
    .o_error_set            ( error_set )
  );
  des_core core (
    .i_clk            ( clk ),
    .i_rst            ( rst ),
    .i_key            ( packet_key ),
    .i_key_load       ( key_load ),
    .o_key_load_ready ( key_load_ready ),
    .o_key_ready      ( key_ready ),
    .i_data           ( in_data ),
    .i_valid          ( in_valid ),
    .o_ready          ( core_ready ),
    .o_data           ( out_data ),
    .o_valid          ( core_valid ),
    .i_ready          ( out_ready ),
    .o_busy           ( core_busy )
  );
  always @( posedge clk )begin
    cycle <= cycle + 1;
    if( rst || start_accept ) begin source_index <= 0; result_index <= 0; end
    else begin
      if( input_accept )
        source_index <= source_index + 1;
      if( output_accept ) begin
        if( result_index >= 3 ) $fatal(1, "Too many packet results");
        if( out_data !== expected[key_index*3+result_index] )
          $fatal(1, "Packet result %0d mismatch: %016h", result_index, out_data);
        $display("RESULT key_set=%0d block=%0d ciphertext=%016h", key_index, result_index, out_data);
        result_index <= result_index + 1; fifo_empty <= 0;
      end
    end
  end
  // Source keeps valid/data stable until an actual transfer.
  always @( negedge clk )begin
    if( !in_valid || core_ready )
      source_allowed = (cycle % 5 != 0);
  end
  task check(input logic condition, input string message);
    if( condition !== 1'b1 ) $fatal(1, "FAIL: %s", message);
    checks++;
  endtask
  task start_packet;
    @( negedge clk ); start_req = 1;
    #1; check(start_accept, "START accepted");
    @( posedge clk );#1; check(busy && !done, "packet became BUSY");
    @( negedge clk ); start_req = 0;
  endtask
  task wait_done;
    integer n;
    n = 0;
    while( !done ) begin @( posedge clk );#1; n++; if( n > 160 )$fatal(1, "DONE timeout"); end
    check(input_count == 3 && output_count == 3 && result_index == 3, "3 input and 3 output transfers");
    check(!busy && !ready, "DONE with unread FIFO results");
  endtask
  initial begin
    $readmemh("tb/packet_expected.mem", expected);
    if( $test$plusargs("wave") ) begin $dumpfile("sim/packet_ctrl.vcd");$dumpvars(0, tb_des_packet_ctrl); end
    repeat( 3 ) @( negedge clk ); rst = 0;
    #1; check(ready && !busy && !done, "idle after reset");
    @( negedge clk ); count_config = 0; start_req = 1;
    #1; check(error_set[0] && !start_accept, "zero block count rejected");
    @( posedge clk );#1; check(!busy, "invalid START does not run");
    @( negedge clk ); count_config = 257;
    #1; check(error_set[0] && !start_accept, "oversize block count rejected");
    @( negedge clk ); start_req = 0; count_config = 3;
    start_packet();
    // Changing configuration does not change the accepted packet.
    key_config = 64'hFFFFFFFFFFFFFFFF; count_config = 1;
    #1; check(packet_key == 64'h133457799BBCDFF1 && packet_count == 3, "packet settings latched");
    @( negedge clk ); start_req = 1; config_write = 1;
    #1; check(error_set[1] && error_set[2] && !start_accept, "BUSY start/write rejected");
    @( negedge clk ); start_req = 0; config_write = 0;
    // Hold the receiver long enough for the first output to wait in the core.
    force_stall = 1;
    repeat( 75 ) @( negedge clk );
    check(busy && !done && output_count == 0, "output stall prevents premature DONE");
    check(core_valid, "result held at stalled output");
    force_stall = 0;
    wait_done();
    @( negedge clk ); irq_enable = 1;
    #1; check(irq, "DONE interrupt enabled");
    repeat( 4 ) @( negedge clk );
    check(done, "DONE is sticky");
    start_req = 1;
    #1; check(error_set[1] && !start_accept, "unread results block START");
    @( negedge clk ); start_req = 0; fifo_empty = 1; result_hi_pending = 1;
    #1; check(!ready, "pending upper result half blocks START");
    @( negedge clk ); result_hi_pending = 0;
    #1; check(ready && done, "READY after all results drained");
    key_index = 1; key_config = 0; count_config = 3;
    start_packet();
    check(!irq, "accepted START clears DONE/IRQ");
    wait_done();
    @( negedge clk ); fifo_empty = 1;
    start_packet();
    repeat( 7 ) @( negedge clk ); rst = 1;
    @( posedge clk );#1;
    check(!done && !busy && input_count == 0 && output_count == 0, "reset aborts packet");
    @( negedge clk ); fifo_empty = 1; rst = 0;
    #1; check(ready && !core_busy, "ready after reset and core valid cleared");
    start_packet(); wait_done();
    all_done = 1;
    $display("PASS tb_des_packet_ctrl: %0d checks, 3 complete packets, reset abort, real DES core", checks);
    if( $test$plusargs("batch") ) $finish;
  end
  initial begin #20000; if( !all_done )$fatal(1, "Global timeout"); end
endmodule
