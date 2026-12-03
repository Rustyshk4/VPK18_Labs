`timescale 1ns/1ps
`default_nettype none

// Lab-2 single-block demonstration wrapper. This is not the future Avalon IP top.
// i_start is accepted only with o_ready. Key and plaintext are captured together.
// o_done is sticky until a new accepted start or reset. Reset is active-high synchronous.
module des_top (
  input  logic        i_clk,
  input  logic        i_rst,
  input  logic        i_start,
  input  logic [63:0] i_plaintext,
  input  logic [63:0] i_key,

  output logic [63:0] o_ciphertext,
  output logic        o_ready,
  output logic        o_busy,
  output logic        o_done
);
  localparam [1:0] IDLE = 2'd0, LOAD_KEY = 2'd1, SEND = 2'd2, WAIT_RESULT = 2'd3;
  logic [1:0] state, next_state;
  logic [63:0] saved_key, saved_plaintext, result;
  logic start_accept, key_ready, key_load_ready, core_ready, result_valid, result_accept;
  assign o_ready = (state == IDLE) && !i_rst;
  assign o_busy = (state != IDLE) && !i_rst;
  assign start_accept = i_start && o_ready;
  assign result_accept = (state == WAIT_RESULT) && result_valid;
  des_reg_ce #(
    .WIDTH ( 64 )
  ) u_saved_key (
    .i_clk  ( i_clk ),
    .i_rst  ( i_rst ),
    .i_ce   ( start_accept ),
    .i_data ( i_key ),
    .o_data ( saved_key )
  );
  des_reg_ce #(
    .WIDTH ( 64 )
  ) u_saved_plaintext (
    .i_clk  ( i_clk ),
    .i_rst  ( i_rst ),
    .i_ce   ( start_accept ),
    .i_data ( i_plaintext ),
    .o_data ( saved_plaintext )
  );
  des_reg_ce #(
    .WIDTH ( 64 )
  ) u_result (
    .i_clk  ( i_clk ),
    .i_rst  ( i_rst ),
    .i_ce   ( result_accept ),
    .i_data ( result ),
    .o_data ( o_ciphertext )
  );
  des_reg_ce #(
    .WIDTH ( 1 )
  ) u_done (
    .i_clk  ( i_clk ),
    .i_rst  ( i_rst ),
    .i_ce   ( start_accept || result_accept ),
    .i_data ( result_accept ),
    .o_data ( o_done )
  );
  des_core u_core (
    .i_clk            ( i_clk ),
    .i_rst            ( i_rst ),
    .i_key            ( saved_key ),
    .i_key_load       ( state == LOAD_KEY ),
    .o_key_load_ready ( key_load_ready ),
    .o_key_ready      ( key_ready ),
    .i_data           ( saved_plaintext ),
    .i_valid          ( state == SEND ),
    .o_ready          ( core_ready ),
    .o_data           ( result ),
    .o_valid          ( result_valid ),
    .i_ready          ( state == WAIT_RESULT ),
    .o_busy           ()
  );
  // One always_ff, one state register. State transitions use a case statement.

  always_ff @( posedge i_clk ) begin
    if( i_rst )
      state <= IDLE;
    else
      state <= next_state;
  end

  always_comb begin
    next_state = state;
    case( state )
      IDLE: begin
        if( start_accept )
          next_state = LOAD_KEY;
      end
      LOAD_KEY: begin
        if( key_load_ready )
          next_state = SEND;
      end
      SEND: begin
        if( key_ready && core_ready )
          next_state = WAIT_RESULT;
      end
      WAIT_RESULT: begin
        if( result_valid )
          next_state = IDLE;
      end
      default: next_state = IDLE;
    endcase
  end
endmodule

`default_nettype wire
