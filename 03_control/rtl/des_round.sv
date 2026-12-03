`timescale 1ns/1ps
`default_nettype none

// Four registered stages A/B/C/D. All paths share i_ce.
module des_round (
  input  logic        i_clk,
  input  logic        i_rst,
  input  logic        i_ce,
  input  logic        i_valid,
  input  logic [31:0] i_l,
  input  logic [31:0] i_r,
  input  logic [47:0] i_subkey,

  output logic [31:0] o_l,
  output logic [31:0] o_r,
  output logic        o_valid,
  output logic        o_busy
);
  logic [31:0] l0, r0, l1, r1, l2, r2, f_res;
  logic [3:0] valid_pipe;
  des_reg_ce #(
    .WIDTH ( 32 )
  ) u_l0 (
    .i_clk  ( i_clk ),
    .i_rst  ( i_rst ),
    .i_ce   ( i_ce ),
    .i_data ( i_l ),
    .o_data ( l0 )
  );
  des_reg_ce #(
    .WIDTH ( 32 )
  ) u_r0 (
    .i_clk  ( i_clk ),
    .i_rst  ( i_rst ),
    .i_ce   ( i_ce ),
    .i_data ( i_r ),
    .o_data ( r0 )
  );
  des_reg_ce #(
    .WIDTH ( 32 )
  ) u_l1 (
    .i_clk  ( i_clk ),
    .i_rst  ( i_rst ),
    .i_ce   ( i_ce ),
    .i_data ( l0 ),
    .o_data ( l1 )
  );
  des_reg_ce #(
    .WIDTH ( 32 )
  ) u_r1 (
    .i_clk  ( i_clk ),
    .i_rst  ( i_rst ),
    .i_ce   ( i_ce ),
    .i_data ( r0 ),
    .o_data ( r1 )
  );
  des_reg_ce #(
    .WIDTH ( 32 )
  ) u_l2 (
    .i_clk  ( i_clk ),
    .i_rst  ( i_rst ),
    .i_ce   ( i_ce ),
    .i_data ( l1 ),
    .o_data ( l2 )
  );
  des_reg_ce #(
    .WIDTH ( 32 )
  ) u_r2 (
    .i_clk  ( i_clk ),
    .i_rst  ( i_rst ),
    .i_ce   ( i_ce ),
    .i_data ( r1 ),
    .o_data ( r2 )
  );
  des_reg_ce #(
    .WIDTH ( 32 )
  ) u_lout (
    .i_clk  ( i_clk ),
    .i_rst  ( i_rst ),
    .i_ce   ( i_ce ),
    .i_data ( r2 ),
    .o_data ( o_l )
  );
  des_reg_ce #(
    .WIDTH ( 32 )
  ) u_rout (
    .i_clk  ( i_clk ),
    .i_rst  ( i_rst ),
    .i_ce   ( i_ce ),
    .i_data ( l2 ^ f_res ),
    .o_data ( o_r )
  );
  f_function u_f (
    .i_clk    ( i_clk ),
    .i_rst    ( i_rst ),
    .i_ce     ( i_ce ),
    .i_r      ( r0 ),
    .i_subkey ( i_subkey ),
    .o_f      ( f_res )
  );
  des_reg_ce #(
    .WIDTH ( 4 )
  ) u_valid (
    .i_clk  ( i_clk ),
    .i_rst  ( i_rst ),
    .i_ce   ( i_ce ),
    .i_data ( {valid_pipe[2:0], i_valid} ),
    .o_data ( valid_pipe )
  );
  assign o_valid = valid_pipe[3];
  assign o_busy =  | valid_pipe;
endmodule

`default_nettype wire
