`timescale 1ns/1ps
`default_nettype none

// 16 independent key registers load simultaneously before a packet starts.
// Packed output: K1 = [767:720], ... K16 = [47:0].
module key_scheduler (
  input  logic         i_clk,
  input  logic         i_rst,
  input  logic         i_load,
  input  logic [63:0]  i_key,

  output logic [767:0] o_round_keys,
  output logic         o_ready
);
  logic [55:0] cd [0:16];
  des_pc1 u_pc1 (
    .i_data ( i_key ),
    .o_data ( cd[0] )
  );
  genvar i;
  generate for( i = 0; i < 16; i = i + 1 ) begin : g_key
    localparam SHIFT = ((i == 0) || (i == 1) || (i == 8) || (i == 15)) ? 1 : 2;
    des_keygen #(
      .SHIFT ( SHIFT )
    ) u_keygen (
      .i_clk  ( i_clk ),
      .i_rst  ( i_rst ),
      .i_load ( i_load ),
      .i_cd   ( cd[i] ),
      .o_cd   ( cd[i+1] ),
      .o_key  ( o_round_keys[767-i*48 -: 48] )
    );
  end endgenerate
  des_reg_ce #(
    .WIDTH ( 1 )
  ) u_ready (
    .i_clk  ( i_clk ),
    .i_rst  ( i_rst ),
    .i_ce   ( i_load ),
    .i_data ( 1'b1 ),
    .o_data ( o_ready )
  );
endmodule

`default_nettype wire
