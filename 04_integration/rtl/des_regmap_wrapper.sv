`timescale 1ns/1ps
`default_nettype none
// Top-level wrapper for the Avalon register map and DES packet datapath.
module des_regmap_wrapper (
  input  logic i_clk,
  input  logic i_rst,
  avalon_mm_intf.agent io_avalon,
  output logic o_irq
);
  localparam MEM_DEPTH = des_regs_pkg::MEM_DEPTH;
  localparam RAM_AW = $clog2(MEM_DEPTH);
  localparam FIFO_DEPTH = 1 << RAM_AW;
  logic soft_reset, start_req, irq_enable, compute_reset;
  logic [63:0] key_config, packet_key;
  logic [31:0] block_count, packet_count, input_count, output_count;
  logic ready, busy, done, start_accept, key_load, input_enable;
  logic key_load_ready, key_ready, core_valid, core_busy;
  logic [63:0] input_data, output_data;
  logic input_valid;
  logic fifo_full, fifo_empty, fifo_pop, result_pending, result_available;
  logic [$clog2(FIFO_DEPTH+1)-1:0] fifo_count;
  logic [63:0] fifo_data;
  logic [4:0] error_set, error_flags;
  logic [2:0] ctrl_error_set;
  logic result_lo_req, result_hi_req, result_lo_ack, result_hi_ack;
  logic [31:0] result_lo_data, result_hi_data;
  logic ram_req, ram_write, ram_rd_ack, ram_wr_ack, ram_core_read;
  logic [RAM_AW+2:0] ram_byte_addr;
  logic [RAM_AW-1:0] ram_core_addr;
  logic [RAM_AW:0] ram_reads;
  logic [31:0] ram_wr_data, ram_wr_biten, ram_rd_data;
  logic [63:0] ram_bus_data;
  logic [7:0] ram_byte_enable;
  logic [63:0] ram_write_word;
  logic ram_upper_half;
  logic [RAM_AW-1:0] ram_bus_addr;
  des_regs_pkg::des_regs__in_t hwif_in;
  des_regs_pkg::des_regs__out_t hwif_out;
  logic bus_config_write, config_write_attempt;
  logic config_address;
  assign compute_reset = i_rst || soft_reset;
  // Observe accepted bus writes; no hierarchy access into generated RTL.

  always_comb begin
    case( io_avalon.address )
      14'h0006, 14'h0007, 14'h0008: config_address = 1'b1;
      default: config_address = 1'b0;
    endcase
  end
  assign bus_config_write = io_avalon.write && !io_avalon.waitrequest && ( | io_avalon.byteenable) && config_address;
  assign config_write_attempt = bus_config_write || (ram_req && ram_write && ( | ram_wr_biten));
  assign error_set[2:0] = ctrl_error_set;

  des_regs u_regs (
    .i_clk     ( i_clk ),
    .i_rst     ( i_rst ),
    .io_avalon ( io_avalon ),
    .i_hwif    ( hwif_in ),
    .o_hwif    ( hwif_out )
  );

  assign soft_reset = hwif_out.REGS.reset_control.soft_reset.value;
  assign start_req = hwif_out.REGS.start_command.start_req.value;
  assign irq_enable = hwif_out.REGS.irq_enable.done_ie.value;
  assign key_config = {hwif_out.REGS.key_hi.value.value, hwif_out.REGS.key_lo.value.value};
  assign block_count = hwif_out.REGS.block_count.value.value;
  assign error_flags = {hwif_out.REGS.error_flags.result_read_order.value,
    hwif_out.REGS.error_flags.result_empty.value,
    hwif_out.REGS.error_flags.write_while_busy.value,
    hwif_out.REGS.error_flags.start_rejected.value,
    hwif_out.REGS.error_flags.invalid_block_count.value};
  assign result_lo_req = hwif_out.REGS.result_lo.req;
  assign result_hi_req = hwif_out.REGS.result_hi.req;
  assign ram_req = hwif_out.data_ram.req;
  assign ram_write = hwif_out.data_ram.req_is_wr;
  assign ram_byte_addr = hwif_out.data_ram.addr;
  assign ram_wr_data = hwif_out.data_ram.wr_data;
  assign ram_wr_biten = hwif_out.data_ram.wr_biten;

  always_comb begin
    hwif_in.REGS.status.ready.next = ready;
    hwif_in.REGS.status.busy.next = busy;
    hwif_in.REGS.status.done.next = done;
    hwif_in.REGS.status.result_available.next = result_available;
    hwif_in.REGS.status.result_hi_pending.next = result_pending;
    hwif_in.REGS.status.error.next =  | error_flags;
    hwif_in.REGS.error_flags.invalid_block_count.hwset = error_set[0] && !soft_reset;
    hwif_in.REGS.error_flags.start_rejected.hwset = error_set[1] && !soft_reset;
    hwif_in.REGS.error_flags.write_while_busy.hwset = error_set[2] && !soft_reset;
    hwif_in.REGS.error_flags.result_empty.hwset = error_set[3] && !soft_reset;
    hwif_in.REGS.error_flags.result_read_order.hwset = error_set[4] && !soft_reset;
    hwif_in.REGS.result_lo.rd_ack = result_lo_ack;
    hwif_in.REGS.result_lo.rd_data.data = result_lo_data;
    hwif_in.REGS.result_hi.rd_ack = result_hi_ack;
    hwif_in.REGS.result_hi.rd_data.data = result_hi_data;
    hwif_in.data_ram.rd_ack = ram_rd_ack;
    hwif_in.data_ram.wr_ack = ram_wr_ack;
    hwif_in.data_ram.rd_data = ram_rd_data;
  end

  des_packet_ctrl #(
    .MEM_DEPTH ( MEM_DEPTH )
  ) u_ctrl (
    .i_clk                  ( i_clk ),
    .i_rst                  ( compute_reset ),
    .i_start_req            ( start_req ),
    .i_key_config           ( key_config ),
    .i_count_config         ( block_count ),
    .i_fifo_empty           ( fifo_empty ),
    .i_result_hi_pending    ( result_pending ),
    .i_key_load_ready       ( key_load_ready ),
    .i_key_ready            ( key_ready ),
    .i_input_valid          ( input_valid ),
    .i_output_valid         ( core_valid ),
    .i_config_write_attempt ( config_write_attempt ),
    .i_irq_enable           ( irq_enable ),
    .o_ready                ( ready ),
    .o_busy                 ( busy ),
    .o_done                 ( done ),
    .o_irq                  ( o_irq ),
    .o_start_accept         ( start_accept ),
    .o_key_load             ( key_load ),
    .o_input_enable         ( input_enable ),
    .o_packet_key           ( packet_key ),
    .o_packet_count         ( packet_count ),
    .o_input_count          ( input_count ),
    .o_output_count         ( output_count ),
    .o_error_set            ( ctrl_error_set )
  );
  // Avalon writes one 32-bit half at a time. Keep byte masking and
  // bus acknowledgments here so the RAM is just a write port and two read ports.
  assign ram_bus_addr = ram_byte_addr[RAM_AW+2:3];
  assign ram_wr_ack = ram_req && ram_write && !i_rst;
  assign ram_write_word = {ram_wr_data, ram_wr_data};
  assign ram_byte_enable = ram_byte_addr[2]
    ? {ram_wr_biten[24], ram_wr_biten[16], ram_wr_biten[8], ram_wr_biten[0], 4'b0000}
    : {4'b0000, ram_wr_biten[24], ram_wr_biten[16], ram_wr_biten[8], ram_wr_biten[0]};
  assign ram_rd_data = ram_upper_half ? ram_bus_data[63:32] : ram_bus_data[31:0];

  always_ff @( posedge i_clk ) begin
    ram_rd_ack <= ram_req && !ram_write && !i_rst;
  end

  always_ff @( posedge i_clk ) begin
    if( ram_req && !ram_write )
      ram_upper_half <= ram_byte_addr[2];
  end

  // Issue an address per clock and delay valid by the RAM read latency.
  assign ram_core_addr = ram_reads[RAM_AW-1:0];
  assign ram_core_read = input_enable && (ram_reads < packet_count);

  always_ff @( posedge i_clk ) begin
    if( compute_reset || start_accept )
      ram_reads <= '0;
    else if( ram_core_read )
      ram_reads <= ram_reads + 1'b1;
  end

  always_ff @( posedge i_clk ) begin
    input_valid <= ram_core_read;
  end
  // Byte banks let Quartus 9.1 infer block RAM and preserve Avalon byteenable.
  genvar lane;
  generate
    for( lane = 0; lane < 8; lane = lane + 1 ) begin : g_ram_byte
      des_input_ram #(
        .DATA_WIDTH ( 8 ),
        .ADDR_WIDTH ( RAM_AW )
      ) u_ram (
        .i_clk        ( i_clk ),
        .i_wren_a     ( ram_wr_ack && !busy && ram_byte_enable[lane] ),
        .i_address_a  ( ram_bus_addr ),
        .i_data_a     ( ram_write_word[8*lane +: 8] ),
        .i_address_b1 ( ram_bus_addr ),
        .i_address_b2 ( ram_core_addr ),
        .o_q_b1       ( ram_bus_data[8*lane +: 8] ),
        .o_q_b2       ( input_data[8*lane +: 8] )
      );
    end
  endgenerate

  des_core u_core (
    .i_clk            ( i_clk ),
    .i_rst            ( compute_reset ),
    .i_key            ( packet_key ),
    .i_key_load       ( key_load ),
    .o_key_load_ready ( key_load_ready ),
    .o_key_ready      ( key_ready ),
    .i_data           ( input_data ),
    .i_valid          ( input_valid ),
    .o_data           ( output_data ),
    .o_valid          ( core_valid ),
    .o_busy           ( core_busy )
  );
  des_result_fifo #(
    .DATA_WIDTH ( 64 ),
    .DEPTH      ( FIFO_DEPTH )
  ) u_fifo (
    .i_clk   ( i_clk ),
    .i_rst   ( compute_reset ),
    .i_wr_en ( core_valid ),
    .i_rd_en ( fifo_pop ),
    .i_data  ( output_data ),
    .o_data  ( fifo_data ),
    .o_full  ( fifo_full ),
    .o_empty ( fifo_empty ),
    .o_count ( fifo_count )
  );
  des_result_reader u_result_reader (
    .i_clk         ( i_clk ),
    .i_rst         ( compute_reset ),
    .i_lo_req      ( result_lo_req ),
    .i_hi_req      ( result_hi_req ),
    .i_fifo_empty  ( fifo_empty ),
    .i_fifo_data   ( fifo_data ),
    .o_pop         ( fifo_pop ),
    .o_lo_ack      ( result_lo_ack ),
    .o_hi_ack      ( result_hi_ack ),
    .o_lo_data     ( result_lo_data ),
    .o_hi_data     ( result_hi_data ),
    .o_pending     ( result_pending ),
    .o_available   ( result_available ),
    .o_empty_error ( error_set[3] ),
    .o_order_error ( error_set[4] )
  );
endmodule
`default_nettype wire
