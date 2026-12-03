`timescale 1ns/1ps
// Instructor-style wrapper: bus interface instance, generated regblock,
// explicit hwif_in/hwif_out conversion. No packet/FIFO controller here.
module des_regmap_wrapper (
  input  logic                                         i_clk,
  input  logic                                         i_rst,
  input  logic                                         i_avalon_read,
  input  logic                                         i_avalon_write,
  input  logic [13:0]                                  i_avalon_address,
  input  logic [31:0]                                  i_avalon_writedata,
  input  logic [3:0]                                   i_avalon_byteenable,

  output logic                                         o_avalon_waitrequest,
  output logic                                         o_avalon_readdatavalid,
  output logic                                         o_avalon_writeresponsevalid,
  output logic [31:0]                                  o_avalon_readdata,
  output logic [1:0]                                   o_avalon_response,

  input  logic                                         i_ready,
  input  logic                                         i_busy,
  input  logic                                         i_done,
  input  logic                                         i_result_available,
  input  logic                                         i_result_hi_pending,
  input  logic [4:0]                                   i_error_set,

  output logic                                         o_soft_reset,
  output logic                                         o_start_req,
  output logic                                         o_irq_enable,
  output logic [63:0]                                  o_key,
  output logic [31:0]                                  o_block_count,
  output logic [4:0]                                   o_error_flags,
  output logic                                         o_result_lo_req,
  output logic                                         o_result_hi_req,

  input  logic                                         i_result_lo_ack,
  input  logic                                         i_result_hi_ack,
  input  logic [31:0]                                  i_result_lo_data,
  input  logic [31:0]                                  i_result_hi_data,

  output logic                                         o_ram_req,
  output logic                                         o_ram_write,
  output logic [$clog2(des_regs_pkg::MEM_DEPTH*8)-1:0] o_ram_byte_addr,
  output logic [31:0]                                  o_ram_wr_data,
  output logic [31:0]                                  o_ram_wr_biten,

  input  logic                                         i_ram_rd_ack,
  input  logic                                         i_ram_wr_ack,
  input  logic [31:0]                                  i_ram_rd_data
);
  avalon_mm_intf #(.DATA_WIDTH(32), .ADDR_WIDTH(14)) avalon_if();
  des_regs_pkg::des_regs__in_t hwif_in;
  des_regs_pkg::des_regs__out_t hwif_out;

  assign avalon_if.read = i_avalon_read;
  assign avalon_if.write = i_avalon_write;
  assign avalon_if.address = i_avalon_address;
  assign avalon_if.writedata = i_avalon_writedata;
  assign avalon_if.byteenable = i_avalon_byteenable;
  assign o_avalon_waitrequest = avalon_if.waitrequest;
  assign o_avalon_readdatavalid = avalon_if.readdatavalid;
  assign o_avalon_writeresponsevalid = avalon_if.writeresponsevalid;
  assign o_avalon_readdata = avalon_if.readdata;
  assign o_avalon_response = avalon_if.response;

  des_regs u_regs (
    .i_clk     ( i_clk ),
    .i_rst     ( i_rst ),
    .io_avalon ( avalon_if ),
    .i_hwif    ( hwif_in ),
    .o_hwif    ( hwif_out )
  );

  assign o_soft_reset = hwif_out.REGS.reset_control.soft_reset.value;
  assign o_start_req = hwif_out.REGS.start_command.start_req.value;
  assign o_irq_enable = hwif_out.REGS.irq_enable.done_ie.value;
  assign o_key = {hwif_out.REGS.key_hi.value.value, hwif_out.REGS.key_lo.value.value};
  assign o_block_count = hwif_out.REGS.block_count.value.value;
  assign o_error_flags = {hwif_out.REGS.error_flags.result_read_order.value,
    hwif_out.REGS.error_flags.result_empty.value,
    hwif_out.REGS.error_flags.write_while_busy.value,
    hwif_out.REGS.error_flags.start_rejected.value,
    hwif_out.REGS.error_flags.invalid_block_count.value};
  assign o_result_lo_req = hwif_out.REGS.result_lo.req;
  assign o_result_hi_req = hwif_out.REGS.result_hi.req;
  assign o_ram_req = hwif_out.data_ram.req;
  assign o_ram_write = hwif_out.data_ram.req_is_wr;
  assign o_ram_byte_addr = hwif_out.data_ram.addr;
  assign o_ram_wr_data = hwif_out.data_ram.wr_data;
  assign o_ram_wr_biten = hwif_out.data_ram.wr_biten;

  always_comb begin
    hwif_in.REGS.status.ready.next = i_ready;
    hwif_in.REGS.status.busy.next = i_busy;
    hwif_in.REGS.status.done.next = i_done;
    hwif_in.REGS.status.result_available.next = i_result_available;
    hwif_in.REGS.status.result_hi_pending.next = i_result_hi_pending;
    hwif_in.REGS.status.error.next =  | o_error_flags;
    hwif_in.REGS.error_flags.invalid_block_count.hwset = i_error_set[0] && !o_soft_reset;
    hwif_in.REGS.error_flags.start_rejected.hwset = i_error_set[1] && !o_soft_reset;
    hwif_in.REGS.error_flags.write_while_busy.hwset = i_error_set[2] && !o_soft_reset;
    hwif_in.REGS.error_flags.result_empty.hwset = i_error_set[3] && !o_soft_reset;
    hwif_in.REGS.error_flags.result_read_order.hwset = i_error_set[4] && !o_soft_reset;
    hwif_in.REGS.result_lo.rd_ack = i_result_lo_ack;
    hwif_in.REGS.result_lo.rd_data.data = i_result_lo_data;
    hwif_in.REGS.result_hi.rd_ack = i_result_hi_ack;
    hwif_in.REGS.result_hi.rd_data.data = i_result_hi_data;
    hwif_in.data_ram.rd_ack = i_ram_rd_ack;
    hwif_in.data_ram.wr_ack = i_ram_wr_ack;
    hwif_in.data_ram.rd_data = i_ram_rd_data;
  end
endmodule
