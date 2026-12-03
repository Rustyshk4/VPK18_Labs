`timescale 1ns/1ps
module tb_des_avalon_full_ram;
  localparam integer BLOCKS = 256;
  localparam [63:0] KEY = 64'h133457799BBCDFF1;
  localparam [15:0] RAM_BASE = 16'h1000;

  logic clk = 0, rst = 1, all_done = 0;
  always #5 clk = ~clk;
  avalon_mm_intf avalon();
  logic irq;

  integer phase = 0, ram_written = 0, ram_verified = 0, results_matched = 0;
  integer input_burst_words = 0, output_burst_words = 0;
  integer ram_output_file, des_output_file, fifo_output_file;
  time start_time, first_ram_time, first_core_input_time, last_fifo_write_time;
  logic [63:0] plaintext = 0, ciphertext = 0, expected_ciphertext = 0;
  logic [63:0] source_blocks [0:BLOCKS-1];
  logic [63:0] ram_blocks [0:BLOCKS-1];
  logic [63:0] core_blocks [0:BLOCKS-1];
  logic [63:0] cipher_blocks [0:BLOCKS-1];
  logic [63:0] expected [0:BLOCKS-1];
  logic [111:0] expected_round [0:16];
  logic [15:0] first_round_seen;
  logic [63:0] first_ip_state = 0, first_core_ciphertext = 0;
  logic first_ip_seen = 0, first_cipher_seen = 0;
  logic [15:0] byte_addr;
  logic [31:0] lo, hi, status;

  des_regmap_wrapper dut (
    .i_clk     ( clk ),
    .i_rst     ( rst ),
    .io_avalon ( avalon ),
    .o_irq     ( irq )
  );

  task check(input logic condition, input string message);
    if( condition !== 1'b1 )
      $fatal(1, "FAIL phase=%0d: %s", phase, message);
  endtask
  initial begin
    avalon.read = 0;
    avalon.write = 0;
    avalon.address = 0;
    avalon.writedata = 0;
    avalon.byteenable = 4'hf;
  end
  `include "avalon_bfm.svh"

  always @( posedge clk ) begin
    if( dut.start_accept )
      start_time = $time;
    if( dut.ram_core_read && (dut.ram_core_addr == 0) )
      first_ram_time = $time;
    if( input_burst_words > 0 && input_burst_words < BLOCKS )
      check(dut.input_valid === 1'b1, "gap in RAM to DES valid burst");
    if( output_burst_words > 0 && output_burst_words < BLOCKS )
      check(dut.core_valid === 1'b1, "gap in DES to FIFO valid burst");

    if( dut.input_valid ) begin
      check(phase == 3 && input_burst_words < BLOCKS, "unexpected RAM to DES word");
      check(dut.input_data === ram_blocks[input_burst_words], "RAM to DES word out of order");
      input_burst_words <= input_burst_words + 1;
    end
    if( dut.core_valid ) begin
      check(phase == 3 && output_burst_words < BLOCKS && !dut.fifo_full, "unexpected DES to FIFO word");
      check(dut.output_data === expected[output_burst_words], "DES to FIFO word out of order");
      core_blocks[output_burst_words] = dut.output_data;
      $fwrite(des_output_file, "%016h\n", dut.output_data);
      last_fifo_write_time = $time;
      output_burst_words <= output_burst_words + 1;
    end

    if( dut.input_valid && !first_ip_seen ) begin
      first_core_input_time = $time;
      check(first_ram_time - start_time == 20, "START to first RAM read takes two clocks");
      check(first_core_input_time - first_ram_time == 10, "RAM to DES takes one clock");
      first_ip_state <= dut.u_core.ip_data;
      first_ip_seen <= 1;
      check(dut.input_data === source_blocks[0] && dut.u_core.ip_data === expected_round[0][63:0],
        "first block and its initial permutation");
    end
    if( dut.core_valid && !first_cipher_seen ) begin
      check($time - first_core_input_time == 640, "DES input capture to FIFO write takes 64 clocks");
      first_core_ciphertext <= dut.output_data;
      first_cipher_seen <= 1;
      check(dut.output_data === expected[0], "first ciphertext after final permutation");
    end
  end

  // A single in-order packet starts with RAM[0]. The first valid output
  // of each round therefore belongs to that word, even as later words follow.
  genvar round;
  generate for( round = 1; round <= 16; round = round + 1 ) begin : first_round
    logic [31:0] left_half = 0, right_half = 0;
    logic [47:0] subkey = 0;
    logic seen = 0;
    assign first_round_seen[round - 1] = seen;

    always @( negedge clk ) begin
      if( dut.u_core.valid_round[round] && !seen ) begin
        left_half = dut.u_core.l[round];
        right_half = dut.u_core.r[round];
        subkey = dut.u_core.round_keys[767 - (round - 1)*48 -: 48];
        check({subkey, left_half, right_half} === expected_round[round],
          $sformatf("first block round %0d differs from the Python model", round));
        seen = 1;
        $display("BLOCK 0 ROUND %02d: K=%012h L=%08h R=%08h MATCH=1",
            round, subkey, left_half, right_half);
      end
    end
  end endgenerate

  initial begin
    $readmemh("tb/avalon_full_ram_input.mem", source_blocks);
    $readmemh("tb/avalon_full_ram_expected.mem", expected);
    $readmemh("tb/avalon_full_ram_rounds.mem", expected_round);
    ram_output_file = $fopen("sim/full_ram_input_out.hex", "w");
    des_output_file = $fopen("sim/full_ram_des_out.hex", "w");
    fifo_output_file = $fopen("sim/full_ram_fifo_out.hex", "w");
    check(ram_output_file != 0 && des_output_file != 0 && fifo_output_file != 0,
      "open all three HEX output files");
    repeat ( 3 ) @( negedge clk );
    rst = 0;
    bus_read(16'h002c, status);
    check(status === BLOCKS, "CAPACITY must be 256");
    bus_write(16'h0004, 1, 1);
    bus_write(16'h0018, KEY[31:0], 15);
    bus_write(16'h001c, KEY[63:32], 15);
    bus_write(16'h0020, BLOCKS, 15);
    bus_write(16'h0014, 1, 1);
    $display("FULL RAM DEMO: DES / ECB / no padding, KEY=%016h, BLOCK_COUNT=%0d", KEY, BLOCKS);

    phase = 1;
    for( integer index = 0; index < BLOCKS; index++ ) begin
      plaintext = source_blocks[index];
      check(!$isunknown(plaintext), $sformatf("missing or invalid input word %0d", index));
      byte_addr = RAM_BASE + {5'b0, index[7:0], 3'b000};
      bus_write(byte_addr, plaintext[31:0], 15);
      bus_write(byte_addr + 16'd4, plaintext[63:32], 15);
      ram_written++;
    end
    $display("RAM WRITTEN: %0d x 64 bits, byte offsets 1000..17FC (LO/HI)", ram_written);

    phase = 2;
    for( integer index = 0; index < BLOCKS; index++ ) begin
      byte_addr = RAM_BASE + {5'b0, index[7:0], 3'b000};
      bus_read(byte_addr, lo);
      bus_read(byte_addr + 16'd4, hi);
      ram_blocks[index] = {hi, lo};
      check(ram_blocks[index] === source_blocks[index],
        $sformatf("RAM readback mismatch at block %0d", index));
      $fwrite(ram_output_file, "%016h\n", ram_blocks[index]);
      ram_verified++;
    end
    $display("RAM READBACK PASS: %0d/%0d blocks", ram_verified, BLOCKS);
    $fclose(ram_output_file);

    bus_write(16'h0004, 0, 1);
    bus_read(16'h000c, status);
    check(status === 32'h1, "READY before START");
    phase = 3;
    bus_write(16'h0008, 1, 1);
    wait (irq === 1'b1);
    @( negedge clk );
    check(input_burst_words == BLOCKS && output_burst_words == BLOCKS &&
      !dut.input_valid && !dut.core_valid, "two 256-clock valid bursts completed");
    check(dut.input_count === BLOCKS && dut.output_count === BLOCKS && dut.fifo_count === 9'd256,
      "DONE with all 256 results in FIFO");
    check(first_ip_seen && ( & first_round_seen) && first_cipher_seen,
      "captured IP, all 16 rounds and FP for the first block");
    check(last_fifo_write_time - start_time == 3220, "START to last FIFO write takes 322 clocks");
    check($time - last_fifo_write_time == 5, "DONE and IRQ appear on the last FIFO write clock");
    $display("LATENCY PASS: START -> RAM read 2 clocks; RAM -> DES 1 clock; DES -> FIFO 64 clocks");
    $fclose(des_output_file);
    $display("DONE: input_count=%0d output_count=%0d fifo_count=%0d", dut.input_count, dut.output_count, dut.fifo_count);
    $display("CONTINUOUS VALID: RAM -> DES %0d clocks; DES -> FIFO %0d clocks", input_burst_words, output_burst_words);

    phase = 4;
    for( integer index = 0; index < BLOCKS; index++ ) begin
      bus_read(16'h0024, lo);
      bus_read(16'h0028, hi);
      plaintext = ram_blocks[index];
      ciphertext = {hi, lo};
      cipher_blocks[index] = ciphertext;
      expected_ciphertext = expected[index];
      check(!$isunknown(expected_ciphertext) && (ciphertext === expected_ciphertext),
        $sformatf("DES block %0d: actual=%016h expected=%016h", index, ciphertext, expected_ciphertext));
      check(ciphertext === core_blocks[index], $sformatf("FIFO changed DES block %0d", index));
      $fwrite(fifo_output_file, "%016h\n", ciphertext);
      results_matched++;
      if( index == 0 || index == BLOCKS - 1 )
        $display("BLOCK %0d: PLAINTEXT=%016h CIPHERTEXT=%016h EXPECTED=%016h MATCH=1",
            index, plaintext, ciphertext, expected_ciphertext);
    end
    bus_read(16'h000c, status);
    check(status === 32'h5, "READY and DONE after draining all results");
    bus_read(16'h0010, status);
    check(status === 32'h0, "no IP errors");
    $fclose(fifo_output_file);
    phase = 5;
    all_done = 1;
    $display("HEX files written: sim/full_ram_input_out.hex, sim/full_ram_des_out.hex, sim/full_ram_fifo_out.hex");
    $display("PASS tb_des_avalon_full_ram: RAM=%0d/%0d; DES matched=%0d/%0d",
        ram_verified, BLOCKS, results_matched, BLOCKS);
    if( $test$plusargs("batch") )
      $finish;
  end

  initial begin
    #150000;
    if( !all_done )
      $fatal(1, "Full RAM test timeout, phase=%0d", phase);
  end
endmodule
