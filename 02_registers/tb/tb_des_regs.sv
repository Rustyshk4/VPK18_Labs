`timescale 1ns/1ps
// Register-block-only test. External RAM/FIFO requests are acknowledged by stubs.
// These stubs do NOT implement the final packet controller or FIFO semantics.
module tb_des_regs;
  logic all_done = 0;
  import des_regs_pkg:: * ;
  logic clk = 0, rst = 1;
  always #5 clk = ~clk;
  logic avalon_read = 0, avalon_write = 0;
  logic [13:0] avalon_address = 0;
  logic [31:0] avalon_writedata = 0;
  logic [3:0] avalon_byteenable = 4'hF;
  logic avalon_waitrequest, avalon_readdatavalid, avalon_writeresponsevalid;
  logic [31:0] avalon_readdata;
  logic [1:0] avalon_response;
  logic busy = 0, set_error = 0;
  integer checks = 0;
  logic [31:0] actual;
  logic soft_reset, start_req, irq_enabled;
  logic [63:0] key;
  logic [31:0] block_count;
  logic [4:0] error_flags;
  logic result_lo_req, result_hi_req, ram_req, ram_write;
  logic [$clog2(MEM_DEPTH*8)-1:0] ram_byte_addr;
  logic [31:0] ram_wr_data, ram_wr_biten;
  des_regmap_wrapper dut (
    .i_clk                       ( clk ),
    .i_rst                       ( rst ),
    .i_avalon_read               ( avalon_read ),
    .i_avalon_write              ( avalon_write ),
    .i_avalon_address            ( avalon_address ),
    .i_avalon_writedata          ( avalon_writedata ),
    .i_avalon_byteenable         ( avalon_byteenable ),
    .o_avalon_waitrequest        ( avalon_waitrequest ),
    .o_avalon_readdatavalid      ( avalon_readdatavalid ),
    .o_avalon_writeresponsevalid ( avalon_writeresponsevalid ),
    .o_avalon_readdata           ( avalon_readdata ),
    .o_avalon_response           ( avalon_response ),
    .i_ready                     ( !rst && !soft_reset && !busy ),
    .i_busy                      ( busy ),
    .i_done                      ( 1'b0 ),
    .i_result_available          ( 1'b0 ),
    .i_result_hi_pending         ( 1'b0 ),
    .i_error_set                 ( {4'b0, set_error} ),
    .o_soft_reset                ( soft_reset ),
    .o_start_req                 ( start_req ),
    .o_irq_enable                ( irq_enabled ),
    .o_key                       ( key ),
    .o_block_count               ( block_count ),
    .o_error_flags               ( error_flags ),
    .o_result_lo_req             ( result_lo_req ),
    .o_result_hi_req             ( result_hi_req ),
    .i_result_lo_ack             ( result_lo_req ),
    .i_result_hi_ack             ( result_hi_req ),
    .i_result_lo_data            ( 32'h89ABCDEF ),
    .i_result_hi_data            ( 32'h01234567 ),
    .o_ram_req                   ( ram_req ),
    .o_ram_write                 ( ram_write ),
    .o_ram_byte_addr             ( ram_byte_addr ),
    .o_ram_wr_data               ( ram_wr_data ),
    .o_ram_wr_biten              ( ram_wr_biten ),
    .i_ram_rd_ack                ( ram_req && !ram_write ),
    .i_ram_wr_ack                ( ram_req && ram_write ),
    .i_ram_rd_data               ( 32'hCAFEBABE )
  );

  task check(input logic condition, input string message);
    if( condition !== 1'b1 ) $fatal(1, "FAIL: %s", message);
    checks++;
  endtask
  task write_reg(input logic [15:0] byte_address, input logic [31:0] data, input logic [3:0] bytes);
    @( negedge clk );
    avalon_address = byte_address[15:2]; avalon_writedata = data;
    avalon_byteenable = bytes; avalon_write = 1;
    // This bench uses zero-wait external stubs.
    #1; check(!avalon_waitrequest && avalon_writeresponsevalid, "write acknowledgement");
    @( posedge clk );#1;
    @( negedge clk ); avalon_write = 0; avalon_byteenable = 4'hF;
  endtask
  task read_reg(input logic [15:0] byte_address, input logic [31:0] expected);
    bit received;
    integer cycles;
    received = 0; cycles = 0;
    @( negedge clk ); avalon_address = byte_address[15:2]; avalon_read = 1;
    #1; check(!avalon_waitrequest, "read request accepted");
    @( posedge clk );#1;
    if( avalon_readdatavalid ) begin actual = avalon_readdata; received = 1; end
    @( negedge clk ); avalon_read = 0;
    while( !received ) begin
      @( posedge clk );#1; cycles++;
      if( avalon_readdatavalid ) begin actual = avalon_readdata; received = 1; end
      if( cycles > 10 ) $fatal(1, "read response timeout");
    end
    check(actual === expected, "read data");
    check(avalon_response == 0, "Avalon response");
    $display("READ byte address=%04h data=%08h expected=%08h", byte_address, actual, expected);
  endtask

  initial begin
    repeat( 3 ) @( negedge clk ); rst = 0;
    read_reg(16'h0000, 32'h00010000);
    read_reg(16'h002C, 32'd256);
    read_reg(16'h000C, 32'h00000001);
    write_reg(16'h0018, 32'h89ABCDEF, 4'hF);
    write_reg(16'h001C, 32'h13345779, 4'hF);
    write_reg(16'h0020, 1, 4'hF);
    read_reg(16'h0018, 32'h89ABCDEF);
    write_reg(16'h0018, 32'h00000055, 4'h1);
    read_reg(16'h0018, 32'h89ABCD55);
    @( negedge clk ); busy = 1;
    write_reg(16'h0018, 32'hFFFFFFFF, 4'hF);
    write_reg(16'h001C, 32'hFFFFFFFF, 4'hF);
    write_reg(16'h0020, 32'hFFFFFFFF, 4'hF);
    read_reg(16'h0018, 32'h89ABCD55);
    read_reg(16'h001C, 32'h13345779);
    read_reg(16'h0020, 1);
    @( negedge clk ); busy = 0;
    write_reg(16'h0008, 1, 4'h1);
    check(start_req, "START pulse");
    @( posedge clk );#1; check(!start_req, "START self clear");
    read_reg(16'h0008, 0);
    @( negedge clk ); set_error = 1;
    @( posedge clk );#1;
    @( negedge clk ); set_error = 0;
    read_reg(16'h0010, 1);
    write_reg(16'h0010, 1, 4'h0);
    read_reg(16'h0010, 1);
    write_reg(16'h0010, 1, 4'h1);
    read_reg(16'h0010, 0);
    @( negedge clk ); set_error = 1;
    write_reg(16'h0010, 1, 4'h1);
    check(error_flags[0], "HW event wins over W1C");
    @( negedge clk ); set_error = 0;
    write_reg(16'h0014, 1, 4'h1);
    write_reg(16'h0004, 1, 4'h1);
    repeat( 2 ) @( negedge clk );
    read_reg(16'h0010, 0);
    read_reg(16'h0018, 32'h89ABCD55);
    read_reg(16'h0014, 1);
    write_reg(16'h0008, 1, 4'h1);
    check(!start_req, "START blocked by software reset");
    write_reg(16'h0004, 0, 4'h1);
    read_reg(16'h0024, 32'h89ABCDEF);
    read_reg(16'h0028, 32'h01234567);
    read_reg(16'h1000, 32'hCAFEBABE);
    read_reg(16'h1004, 32'hCAFEBABE);
    read_reg(16'h0030, 0);
    all_done = 1;
    $display("PASS tb_des_regs: %0d checks; registers and external address decoding", checks);
    // GUI script runs a bounded interval and keeps this simulation loaded.
    if( $test$plusargs("batch") ) $finish;
  end
  initial begin #10000; if( !all_done )$fatal(1, "Register test timeout"); end
endmodule
