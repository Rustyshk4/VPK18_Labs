`timescale 1ns/1ps
`default_nettype none

module des_input_ram #(
  parameter DATA_WIDTH = 64,
  parameter ADDR_WIDTH = 8
) (
  input  logic                  i_clk,
  input  logic                  i_wren_a,
  input  logic [ADDR_WIDTH-1:0] i_address_a,
  input  logic [ADDR_WIDTH-1:0] i_address_b1,
  input  logic [ADDR_WIDTH-1:0] i_address_b2,
  input  logic [DATA_WIDTH-1:0] i_data_a,

  output logic [DATA_WIDTH-1:0] o_q_b1,
  output logic [DATA_WIDTH-1:0] o_q_b2
);
  logic [DATA_WIDTH-1:0] mem [0:(1 << ADDR_WIDTH)-1];

  always_ff @( posedge i_clk ) begin
    if( i_wren_a )
      mem[i_address_a] <= i_data_a;
  end

  always_ff @( posedge i_clk ) begin
    o_q_b1 <= mem[i_address_b1];
    o_q_b2 <= mem[i_address_b2];
  end
endmodule

`default_nettype wire
