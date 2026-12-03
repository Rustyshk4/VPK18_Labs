`timescale 1ns/1ps
`default_nettype none

// One always_ff describes exactly one WIDTH-bit register.
module des_reg_ce #(parameter WIDTH = 32) (
  input  logic             i_clk,
  input  logic             i_rst,
  input  logic             i_ce,
  input  logic [WIDTH-1:0] i_data,

  output logic [WIDTH-1:0] o_data
);

  always_ff @( posedge i_clk ) begin
    if( i_rst )
      o_data <= {WIDTH{1'b0}};
    else if( i_ce )
      o_data <= i_data;
  end
endmodule

`default_nettype wire
