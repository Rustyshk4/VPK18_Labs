`timescale 1ns/1ps
`default_nettype none
// LO pops one word, waits for synchronous FIFO read, then keeps both halves.
// Repeated LO is idempotent. HI consumes the held word. Empty/order reads ack 0.
module des_result_reader (
  input  logic        i_clk,
  input  logic        i_rst,
  input  logic        i_lo_req,
  input  logic        i_hi_req,
  input  logic        i_fifo_empty,
  input  logic [63:0] i_fifo_data,

  output logic        o_pop,
  output logic        o_lo_ack,
  output logic        o_hi_ack,
  output logic [31:0] o_lo_data,
  output logic [31:0] o_hi_data,
  output logic        o_pending,
  output logic        o_available,
  output logic        o_empty_error,
  output logic        o_order_error
);
  logic waiting, pending;
  logic [63:0] held_data;
  assign o_pop = i_lo_req && !pending && !waiting && !i_fifo_empty && !i_rst;
  assign o_lo_ack = (waiting && !i_rst) || (i_lo_req && (pending || i_fifo_empty || i_rst));
  assign o_hi_ack = i_hi_req;

  always_comb begin
    case( {i_rst, waiting, pending} )
      3'b010, 3'b011: o_lo_data = i_fifo_data[31:0];
      3'b001: o_lo_data = held_data[31:0];
      default: o_lo_data = 32'b0;
    endcase
    case( {i_rst, pending} )
      2'b01: o_hi_data = held_data[63:32];
      default: o_hi_data = 32'b0;
    endcase
  end
  assign o_pending = pending || waiting;
  assign o_available = !i_rst && (pending || waiting || !i_fifo_empty);
  assign o_empty_error = i_lo_req && !pending && !waiting && i_fifo_empty && !i_rst;
  assign o_order_error = i_hi_req && !pending && !i_rst;

  always_ff @( posedge i_clk ) begin
    if( i_rst )
      waiting <= 1'b0;
    else
      waiting <= o_pop;
  end

  always_ff @( posedge i_clk ) begin
    if( i_rst )
      pending <= 1'b0;
    else if( waiting )
      pending <= 1'b1;
    else if( i_hi_req && pending )
      pending <= 1'b0;
  end

  always_ff @( posedge i_clk ) begin
    if( i_rst )
      held_data <= 64'b0;
    else if( waiting )
      held_data <= i_fifo_data;
  end
endmodule
`default_nettype wire
