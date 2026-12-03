`timescale 1ns/1ps
`default_nettype none

// Standalone S3: synchronous 64 x 4 ROM, stage C of the round.
// Raw six-bit address; the .mem is preordered for the DES row/column rule.
// Quartus II 9.1 requires a STRING LITERAL in $readmemb, not a parameter.
module sbox3_rom (
  input  logic       i_clk,
  input  logic       i_ce,
  input  logic [5:0] i_addr,

  output logic [3:0] o_data
);
  (* ramstyle = "M4K" *) logic [3:0] rom [0:63];
  initial $readmemb("rom/sbox3.mem", rom);
  // No reset on the ROM read register; reset clears the accompanying valid.

  always_ff @( posedge i_clk ) begin
    if( i_ce )
      o_data <= rom[i_addr];
  end
endmodule

`default_nettype wire
