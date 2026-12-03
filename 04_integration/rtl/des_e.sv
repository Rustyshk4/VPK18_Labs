`timescale 1ns/1ps
`default_nettype none

// E: bit 1 in the DES table is the MSB. Fixed wiring, no storage.
module des_e (
  input  logic [31:0] i_data,

  output logic [47:0] o_data
);
  assign o_data = {
    i_data[0], i_data[31], i_data[30], i_data[29], i_data[28], i_data[27], i_data[28], i_data[27],
    i_data[26], i_data[25], i_data[24], i_data[23], i_data[24], i_data[23], i_data[22], i_data[21],
    i_data[20], i_data[19], i_data[20], i_data[19], i_data[18], i_data[17], i_data[16], i_data[15],
    i_data[16], i_data[15], i_data[14], i_data[13], i_data[12], i_data[11], i_data[12], i_data[11],
    i_data[10], i_data[9], i_data[8], i_data[7], i_data[8], i_data[7], i_data[6], i_data[5],
    i_data[4], i_data[3], i_data[4], i_data[3], i_data[2], i_data[1], i_data[0], i_data[31]
  };
endmodule

`default_nettype wire
