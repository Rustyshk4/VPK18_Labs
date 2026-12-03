`timescale 1ns/1ps
`default_nettype none

// Registered part of f: E/XOR -> X register (B) -> eight ROM outputs (C) -> P.
// i_r comes from the round input register (A). o_f feeds the output register (D).
module f_function (
  input  logic        i_clk,
  input  logic        i_rst,
  input  logic        i_ce,
  input  logic [31:0] i_r,
  input  logic [47:0] i_subkey,

  output logic [31:0] o_f
);
  logic [47:0] expanded_r;
  logic [47:0] xored;
  logic [31:0] s_concat;
  des_e u_e (
    .i_data ( i_r ),
    .o_data ( expanded_r )
  );
  des_reg_ce #(
    .WIDTH ( 48 )
  ) u_x (
    .i_clk  ( i_clk ),
    .i_rst  ( i_rst ),
    .i_ce   ( i_ce ),
    .i_data ( expanded_r ^ i_subkey ),
    .o_data ( xored )
  );
  genvar box;
  generate
    for( box = 0; box < 8; box = box + 1 ) begin : g_sbox
      s_box #(
        .BOX_NUMBER ( box + 1 )
      ) u_sbox (
        .i_clk  ( i_clk ),
        .i_ce   ( i_ce ),
        .i_addr ( xored[47 - 6*box -: 6] ),
        .o_data ( s_concat[31 - 4*box -: 4] )
      );
    end
  endgenerate
  des_p u_p (
    .i_data ( s_concat ),
    .o_data ( o_f )
  );
endmodule

`default_nettype wire
