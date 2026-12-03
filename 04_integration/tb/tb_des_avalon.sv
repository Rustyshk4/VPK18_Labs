`timescale 1ns/1ps
module tb_des_avalon;
  logic clk = 0, rst = 1, all_done = 0;
  always #5 clk = ~clk;
  avalon_mm_intf avalon();
  logic irq;
  integer checks = 0, phase = 0, block_no = 0;
  logic [63:0] demo_key = 64'h133457799BBCDFF1;
  logic [63:0] shown_plaintext = 0, shown_ciphertext = 0, shown_expected = 0;
  logic result_match = 0;
  logic [63:0] result_words[0:10];
  logic [10:0] result_seen = 0, result_matches = 0;
  logic [63:0] blocks[0:7];
  logic [63:0] expected[0:15];
  logic [31:0] value, lo, hi, repeat_lo;
  des_regmap_wrapper dut (
    .i_clk     ( clk ),
    .i_rst     ( rst ),
    .io_avalon ( avalon ),
    .o_irq     ( irq )
  );
  task check(input logic condition, input string message);
    if( condition !== 1'b1 ) $fatal(1, "FAIL phase=%0d: %s", phase, message);
    checks++;
  endtask
  // At most one outstanding bus operation. Sample responses before the edge:
  // PeakRDL without readback retiming can acknowledge internal reads immediately.
  initial begin
    avalon.read = 0;
    avalon.write = 0;
    avalon.address = 0;
    avalon.writedata = 0;
    avalon.byteenable = 4'hf;
  end
  `include "avalon_bfm.svh"
  task read_expect(input logic [15:0] addr, input logic [31:0] exp, input string message);
    logic [31:0] data;
    bus_read(addr, data); check(data === exp, message);
  endtask
  task wait_done;
    integer n;
    n = 0;
    while( dut.start_req ) @( negedge clk );
    while( !dut.done ) begin
      @( negedge clk ); n++;
      if( n > 2000 ) $fatal(1, "DONE timeout");
    end
    check(dut.output_count == dut.packet_count, "all results counted before DONE");
  endtask
  task read_result(input integer key_set, input integer idx, input logic repeat_first);
    integer n;
    n = 0;
    while( !dut.result_available ) begin
      @( negedge clk ); n++; if( n > 2000 )$fatal(1, "result availability timeout");
    end
    bus_read(16'h24, lo);
    if( repeat_first ) begin
      bus_read(16'h24, repeat_lo); check(lo === repeat_lo, "repeated LO does not pop next word");
      check(dut.result_pending, "HI remains pending");
    end
    bus_read(16'h28, hi);
    shown_plaintext = blocks[idx]; shown_expected = expected[key_set*8+idx];
    shown_ciphertext = {hi, lo}; result_match = ({hi, lo} === shown_expected);
    result_words[(key_set==0)?idx:idx+8] = {hi, lo};
    result_seen[(key_set==0)?idx:idx+8] = 1'b1;
    result_matches[(key_set==0)?idx:idx+8] = result_match;
    block_no = idx; check(result_match, "full 64-bit DES result via Avalon");
    $display("RESULT phase=%0d key=%016h block=%0d plaintext=%016h ciphertext=%016h expected=%016h MATCH=%0d",
      phase, demo_key, idx, shown_plaintext, shown_ciphertext, shown_expected, result_match);
  endtask
  initial begin
    for( integer j = 0; j < 11; j++ ) result_words[j] = 0;
    blocks[0] = 64'h0123456789abcdef; blocks[1] = 0; blocks[2] = 64'hffffffffffffffff;
    blocks[3] = 64'h1122334455667788; blocks[4] = 64'hfedcba9876543210;
    blocks[5] = 64'h8000000000000001; blocks[6] = 64'ha5a55a5af00f0ff0; blocks[7] = 64'hdeadbeefcafebabe;
    $readmemh("tb/avalon_expected.mem", expected);
    repeat( 3 ) @( negedge clk ); rst = 0;
    $display("DES complete Avalon-MM IP: byte offsets, 64-bit HEX data, synchronous RAM/FIFO");
    phase = 1;
    read_expect(0, 32'h00010000, "VERSION"); read_expect(16'h2c, 256, "CAPACITY");
    read_expect(16'h0c, 1, "READY after external reset");
    // Software-reset preparation sequence used later by Nios.
    bus_write(4, 1, 1);
    bus_write(16'h18, demo_key[31:0], 15); bus_write(16'h1c, demo_key[63:32], 15);
    bus_write(16'h20, 8, 15); bus_write(16'h14, 1, 1);
    for( integer j = 0; j < 8; j++ ) begin
      bus_write(16'h1000 + {5'b0, j[7:0], 3'b000}, blocks[j][31:0], 15);
      bus_write(16'h1004 + {5'b0, j[7:0], 3'b000}, blocks[j][63:32], 15);
    end
    // RAM edges, byte enable and software reset retention.
    bus_write(16'h17fc, 32'h12345678, 15); bus_write(16'h17fc, 32'h000000aa, 1);
    read_expect(16'h17fc, 32'h123456aa, "last RAM address and byte write");
    read_expect(16'h1000, blocks[0][31:0], "RAM low read");
    read_expect(16'h1004, blocks[0][63:32], "RAM high read");
    bus_write(8, 1, 1); repeat( 3 )@( negedge clk );
    check(!dut.busy && !dut.done, "START ignored under software reset");
    bus_write(4, 0, 1);
    phase = 2; bus_write(8, 1, 1);
    repeat( 5 ) @( negedge clk ); check(dut.busy, "packet started");
    // Forbidden writes acknowledge but must not corrupt active operands.
    bus_write(16'h18, 32'hffffffff, 15); bus_write(16'h20, 1, 15);
    bus_write(16'h1000, 32'hffffffff, 15); bus_write(8, 1, 1);
    read_expect(16'h18, demo_key[31:0], "key write ignored while busy");
    read_expect(16'h20, 8, "length write ignored while busy");
    read_expect(16'h1000, blocks[0][31:0], "RAM write ignored while busy");
    read_expect(16'h10, 6, "busy write and START rejected flags");
    wait_done();
    check(dut.fifo_count == 8, "FIFO contains the complete eight-word packet before reads");
    for( integer j = 0; j < 8; j++ ) read_result(0, j, j == 0);
    wait_done(); repeat( 2 )@( negedge clk );
    check(irq, "DONE interrupt asserted"); check(dut.ready, "READY after result drain");
    read_expect(16'h0c, 32'h25, "READY DONE ERROR status");
    bus_write(16'h10, 31, 1); read_expect(16'h10, 0, "W1C flags");
    bus_write(16'h14, 0, 1); check(!irq, "interrupt masking");
    bus_write(16'h14, 1, 1); check(irq, "interrupt reenable with sticky DONE");
    phase = 3;
    bus_read(16'h24, value); check(value == 0, "empty LO returns zero");
    bus_read(16'h28, value); check(value == 0, "HI without LO returns zero");
    read_expect(16'h10, 24, "empty and read-order flags");
    bus_write(16'h10, 31, 1);
    bus_write(16'h20, 0, 15); bus_write(8, 1, 1);
    read_expect(16'h10, 1, "zero count rejected");
    bus_write(16'h10, 31, 1); bus_write(16'h20, 257, 15); bus_write(8, 1, 1);
    read_expect(16'h10, 1, "over-capacity count rejected");
    bus_write(16'h10, 31, 1);
    // New packet with another key; retained RAM is reused.
    phase = 4; demo_key = 0;
    bus_write(16'h18, 0, 15); bus_write(16'h1c, 0, 15); bus_write(16'h20, 3, 15); bus_write(8, 1, 1);
    wait_done(); check(irq, "second packet IRQ");
    bus_write(8, 1, 1); read_expect(16'h10, 2, "unread FIFO blocks START");
    bus_read(16'h24, lo); check(dut.result_pending, "first half is pending");
    bus_write(8, 1, 1); read_expect(16'h10, 2, "pending result blocks START");
    // Reset clears FIFO, pending half, DONE and errors, but not key/count/RAM/IRQ enable.
    bus_write(4, 1, 1); repeat( 3 )@( negedge clk );
    check(!irq && !dut.busy && !dut.result_pending && dut.fifo_empty, "software reset clears computation and results");
    read_expect(16'h10, 0, "software reset clears errors");
    read_expect(16'h20, 3, "software reset retains length"); read_expect(16'h14, 1, "software reset retains IRQ enable");
    read_expect(16'h1000, blocks[0][31:0], "software reset retains RAM"); bus_write(4, 0, 1);
    // Abort a packet while valid data are inside the real pipeline.
    phase = 5; bus_write(8, 1, 1); repeat( 12 )@( negedge clk );
    check(dut.core_busy, "core pipeline occupied before abort"); bus_write(4, 1, 1);
    repeat( 3 ) @( negedge clk ); check(!dut.core_busy && dut.input_count == 0 && dut.output_count == 0, "reset aborts full pipeline");
    bus_write(4, 0, 1);
    phase = 6; bus_write(8, 1, 1); wait_done();
    for( integer j = 0; j < 3; j++ ) read_result(1, j, j == 0);
    repeat( 2 ) @( negedge clk );
    check(dut.ready && dut.done && irq && dut.error_flags == 0, "clean final state after restart");
    read_expect(16'h0c, 5, "final READY DONE");
    phase = 7; all_done = 1;
    $display("PASS tb_des_avalon: %0d checks; full Avalon -> RAM -> DES -> FIFO -> LO/HI", checks);
    $display("GUI remains open. Final signals, snapshots and Transcript are preserved; no text log files.");
    if( $test$plusargs("batch") ) $finish;
  end
  initial begin #100000; if( !all_done )$fatal(1, "Full IP test timeout"); end
endmodule

