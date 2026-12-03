`timescale 1ns/1ps
`default_nettype none

module s_box #(parameter BOX_NUMBER = 1) (
  input  logic       i_clk,
  input  logic       i_ce,
  input  logic [5:0] i_addr,

  output logic [3:0] o_data
);
  (* ramstyle = "M4K" *) logic [3:0] rom [0:63];

  // Quartus II 9.1 requires literal file names for ROM initialization.
  generate
    case( BOX_NUMBER )
      1: initial $readmemb("rom/sbox1.mem", rom);
      2: initial $readmemb("rom/sbox2.mem", rom);
      3: initial $readmemb("rom/sbox3.mem", rom);
      4: initial $readmemb("rom/sbox4.mem", rom);
      5: initial $readmemb("rom/sbox5.mem", rom);
      6: initial $readmemb("rom/sbox6.mem", rom);
      7: initial $readmemb("rom/sbox7.mem", rom);
      8: initial $readmemb("rom/sbox8.mem", rom);
    endcase
  endgenerate

  always_ff @( posedge i_clk ) begin
    if( i_ce )
      o_data <= rom[i_addr];
  end
endmodule

`default_nettype wire
