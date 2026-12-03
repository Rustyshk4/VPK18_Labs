`timescale 1ns/1ps
`default_nettype none

// Standard FIFO with a registered output. DEPTH is a power of two.
module des_result_fifo #(
  parameter DATA_WIDTH = 64,
  parameter DEPTH = 256
) (
  input  logic                   i_clk,
  input  logic                   i_rst,
  input  logic                   i_wr_en,
  input  logic                   i_rd_en,
  input  logic [DATA_WIDTH-1:0]  i_data,

  output logic [DATA_WIDTH-1:0]  o_data,
  output logic                   o_empty,
  output logic                   o_full,
  output logic [$clog2(DEPTH):0] o_count
);
  localparam PTR_WIDTH = $clog2(DEPTH);
  logic [DATA_WIDTH-1:0] mem [0:DEPTH-1];
  logic [PTR_WIDTH:0] wr_ptr, rd_ptr;

  assign o_full = (wr_ptr[PTR_WIDTH] != rd_ptr[PTR_WIDTH]) &&
        (wr_ptr[PTR_WIDTH-1:0] == rd_ptr[PTR_WIDTH-1:0]);
  assign o_empty = wr_ptr == rd_ptr;
  assign o_count = wr_ptr - rd_ptr;

  always_ff @( posedge i_clk or posedge i_rst ) begin
    if( i_rst )
      wr_ptr <= '0;
    else if( i_wr_en && !o_full )
      wr_ptr <= wr_ptr + 1'b1;
  end

  always_ff @( posedge i_clk or posedge i_rst ) begin
    if( i_rst )
      rd_ptr <= '0;
    else if( i_rd_en && !o_empty )
      rd_ptr <= rd_ptr + 1'b1;
  end

  always_ff @( posedge i_clk ) begin
    if( !i_rst && i_wr_en && !o_full )
      mem[wr_ptr[PTR_WIDTH-1:0]] <= i_data;
  end

  always_ff @( posedge i_clk ) begin
    if( !i_rst && i_rd_en && !o_empty )
      o_data <= mem[rd_ptr[PTR_WIDTH-1:0]];
  end
endmodule

`default_nettype wire
