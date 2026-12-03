`timescale 1ns/1ps
`default_nettype none

// Stream core for the future RAM/FIFO/Avalon wrapper. One key per packet.
// Transfers occur on rising edges with valid && ready. Source holds data while stalled.
module des_core (
  input  logic        i_clk,
  input  logic        i_rst,
  input  logic [63:0] i_key,
  input  logic        i_key_load,

  output logic        o_key_load_ready,
  output logic        o_key_ready,

  input  logic [63:0] i_data,
  input  logic        i_valid,

  output logic        o_ready,
  output logic [63:0] o_data,
  output logic        o_valid,

  input  logic        i_ready,

  output logic        o_busy
);
  logic [63:0] ip_data;
  logic [31:0] l [0:16];
  logic [31:0] r [0:16];
  logic [16:0] valid_round;
  logic [15:0] busy_round;
  logic [767:0] round_keys;
  logic advance, key_accept, key_ready;
  assign o_busy =  | busy_round;
  assign o_key_load_ready = !o_busy && !i_rst;
  assign key_accept = i_key_load && o_key_load_ready;
  assign o_key_ready = key_ready && !i_rst;
  assign o_valid = valid_round[16] && !i_rst;
  assign advance = !o_valid || i_ready;
  assign o_ready = key_ready && advance && !key_accept && !i_rst;
  assign valid_round[0] = i_valid && key_ready && !key_accept && !i_rst;
  key_scheduler u_key_sched (
    .i_clk        ( i_clk ),
    .i_rst        ( i_rst ),
    .i_load       ( key_accept ),
    .i_key        ( i_key ),
    .o_round_keys ( round_keys ),
    .o_ready      ( key_ready )
  );
  des_ip u_ip (
    .i_data ( i_data ),
    .o_data ( ip_data )
  );
  assign l[0] = ip_data[63:32];
  assign r[0] = ip_data[31:0];
  genvar i;
  generate for( i = 0; i < 16; i = i + 1 ) begin : g_round
    des_round u_round (
      .i_clk    ( i_clk ),
      .i_rst    ( i_rst ),
      .i_ce     ( advance ),
      .i_valid  ( valid_round[i] ),
      .i_l      ( l[i] ),
      .i_r      ( r[i] ),
      .i_subkey ( round_keys[767-i*48 -: 48] ),
      .o_l      ( l[i+1] ),
      .o_r      ( r[i+1] ),
      .o_valid  ( valid_round[i+1] ),
      .o_busy   ( busy_round[i] )
    );
  end endgenerate
  des_fp u_fp (
    .i_data ( {r[16], l[16]} ),
    .o_data ( o_data )
  );
endmodule

`default_nettype wire
