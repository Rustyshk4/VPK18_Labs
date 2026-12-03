`timescale 1ns/1ps
`default_nettype none
// Packet controller for the future register/RAM/FIFO integration.
// Counters advance on real ready/valid transfers, never on elapsed cycles.
module des_packet_ctrl #(parameter MEM_DEPTH = 256) (
  input  logic        i_clk,
  input  logic        i_rst,
  input  logic        i_start_req,
  input  logic [63:0] i_key_config,
  input  logic [31:0] i_count_config,
  input  logic        i_fifo_empty,
  input  logic        i_result_hi_pending,
  input  logic        i_key_load_ready,
  input  logic        i_key_ready,
  input  logic        i_input_accept,
  input  logic        i_output_accept,
  input  logic        i_config_write_attempt,
  input  logic        i_irq_enable,

  output logic        o_ready,
  output logic        o_busy,
  output logic        o_done,
  output logic        o_irq,
  output logic        o_start_accept,
  output logic        o_key_load,
  output logic        o_input_enable,
  output logic [63:0] o_packet_key,
  output logic [31:0] o_packet_count,
  output logic [31:0] o_input_count,
  output logic [31:0] o_output_count,
  output logic [2:0]  o_error_set
);
  localparam [2:0] IDLE = 3'd0, LOAD_KEY = 3'd1, RUN = 3'd2, DRAIN = 3'd3, DONE = 3'd4;
  logic [2:0] state, next_state;
  logic [63:0] packet_key;
  logic [31:0] packet_count, input_count, output_count;
  logic idle_state, count_valid, input_step, output_step;
  assign idle_state = (state == IDLE) || (state == DONE);
  assign count_valid = (i_count_config >= 1) && (i_count_config <= MEM_DEPTH);
  assign o_ready = !i_rst && idle_state && i_fifo_empty && !i_result_hi_pending;
  assign o_busy = !i_rst && !idle_state;
  assign o_done = !i_rst && (state == DONE);
  assign o_irq = o_done && i_irq_enable;
  assign o_start_accept = i_start_req && o_ready && count_valid;
  assign o_key_load = !i_rst && (state == LOAD_KEY);
  assign o_input_enable = !i_rst && (state == RUN) && i_key_ready && (input_count < packet_count);
  assign input_step = i_input_accept && o_input_enable;
  assign output_step = i_output_accept && o_busy && (output_count < packet_count);
  assign o_packet_key = packet_key;
  assign o_packet_count = packet_count;
  assign o_input_count = input_count;
  assign o_output_count = output_count;
  // Error events connect to ERROR_FLAGS[2:0]. The register block stores W1C flags.
  assign o_error_set[0] = !i_rst && i_start_req && o_ready && !count_valid;
  assign o_error_set[1] = !i_rst && i_start_req && !o_ready;
  assign o_error_set[2] = !i_rst && i_config_write_attempt && o_busy;

  always_ff @( posedge i_clk ) begin
    if( i_rst )
      state <= IDLE;
    else
      state <= next_state;
  end

  always_ff @( posedge i_clk ) begin
    if( i_rst )
      packet_key <= 64'b0;
    else if( o_start_accept )
      packet_key <= i_key_config;
  end

  always_ff @( posedge i_clk ) begin
    if( i_rst )
      packet_count <= 32'b0;
    else if( o_start_accept )
      packet_count <= i_count_config;
  end

  always_ff @( posedge i_clk ) begin
    if( i_rst )
      input_count <= 32'b0;
    else if( o_start_accept )
      input_count <= 32'b0;
    else if( input_step )
      input_count <= input_count + 1'b1;
  end

  always_ff @( posedge i_clk ) begin
    if( i_rst )
      output_count <= 32'b0;
    else if( o_start_accept )
      output_count <= 32'b0;
    else if( output_step )
      output_count <= output_count + 1'b1;
  end

  always_comb begin
    next_state = state;
    case( state )
      IDLE: begin
        if( o_start_accept )
          next_state = LOAD_KEY;
      end
      LOAD_KEY: begin
        if( i_key_load_ready )
          next_state = RUN;
      end
      RUN: begin
        if( input_step && (input_count + 1'b1 == packet_count) )
          next_state = DRAIN;
      end
      DRAIN: begin
        if( (output_count == packet_count) ||
        (output_step && (output_count + 1'b1 == packet_count)))next_state = DONE;
      end
      DONE: begin
        if( o_start_accept )
          next_state = LOAD_KEY;
      end
      default: next_state = IDLE;
    endcase
  end
endmodule
`default_nettype wire
