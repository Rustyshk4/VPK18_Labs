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
  sbox1_rom u_s1 (
    .i_clk  ( i_clk ),
    .i_ce   ( i_ce ),
    .i_addr ( xored[47 -: 6] ),
    .o_data ( s_concat[31 -: 4] )
  );
  sbox2_rom u_s2 (
    .i_clk  ( i_clk ),
    .i_ce   ( i_ce ),
    .i_addr ( xored[41 -: 6] ),
    .o_data ( s_concat[27 -: 4] )
  );
  sbox3_rom u_s3 (
    .i_clk  ( i_clk ),
    .i_ce   ( i_ce ),
    .i_addr ( xored[35 -: 6] ),
    .o_data ( s_concat[23 -: 4] )
  );
  sbox4_rom u_s4 (
    .i_clk  ( i_clk ),
    .i_ce   ( i_ce ),
    .i_addr ( xored[29 -: 6] ),
    .o_data ( s_concat[19 -: 4] )
  );
  sbox5_rom u_s5 (
    .i_clk  ( i_clk ),
    .i_ce   ( i_ce ),
    .i_addr ( xored[23 -: 6] ),
    .o_data ( s_concat[15 -: 4] )
  );
  sbox6_rom u_s6 (
    .i_clk  ( i_clk ),
    .i_ce   ( i_ce ),
    .i_addr ( xored[17 -: 6] ),
    .o_data ( s_concat[11 -: 4] )
  );
  sbox7_rom u_s7 (
    .i_clk  ( i_clk ),
    .i_ce   ( i_ce ),
    .i_addr ( xored[11 -: 6] ),
    .o_data ( s_concat[7 -: 4] )
  );
  sbox8_rom u_s8 (
    .i_clk  ( i_clk ),
    .i_ce   ( i_ce ),
    .i_addr ( xored[5 -: 6] ),
    .o_data ( s_concat[3 -: 4] )
  );
  des_p u_p (
    .i_data ( s_concat ),
    .o_data ( o_f )
  );
endmodule

`default_nettype wire
