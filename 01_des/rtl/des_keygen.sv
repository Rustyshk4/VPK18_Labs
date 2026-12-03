`timescale 1ns/1ps
`default_nettype none

// One instance per round: CD is combinational; only K_i is registered.
module des_keygen #(parameter SHIFT = 1) (
  input  logic        i_clk,
  input  logic        i_rst,
  input  logic        i_load,
  input  logic [55:0] i_cd,

  output logic [55:0] o_cd,
  output logic [47:0] o_key
);
  logic [47:0] key_next;
  des_rotl28 #(
    .SHIFT ( SHIFT )
  ) u_c (
    .i_data ( i_cd[55:28] ),
    .o_data ( o_cd[55:28] )
  );
  des_rotl28 #(
    .SHIFT ( SHIFT )
  ) u_d (
    .i_data ( i_cd[27:0] ),
    .o_data ( o_cd[27:0] )
  );
  des_pc2 u_pc2 (
    .i_data ( o_cd ),
    .o_data ( key_next )
  );
  des_reg_ce #(
    .WIDTH ( 48 )
  ) u_key (
    .i_clk  ( i_clk ),
    .i_rst  ( i_rst ),
    .i_ce   ( i_load ),
    .i_data ( key_next ),
    .o_data ( o_key )
  );
endmodule

`default_nettype wire
