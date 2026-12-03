`timescale 1ns/1ps
`default_nettype none

// FP: bit 1 in the DES table is the MSB. Fixed wiring, no storage.
module des_fp (
  input  logic [63:0] i_data,

  output logic [63:0] o_data
);
  assign o_data = {
    i_data[24], i_data[56], i_data[16], i_data[48], i_data[8], i_data[40], i_data[0], i_data[32],
    i_data[25], i_data[57], i_data[17], i_data[49], i_data[9], i_data[41], i_data[1], i_data[33],
    i_data[26], i_data[58], i_data[18], i_data[50], i_data[10], i_data[42], i_data[2], i_data[34],
    i_data[27], i_data[59], i_data[19], i_data[51], i_data[11], i_data[43], i_data[3], i_data[35],
    i_data[28], i_data[60], i_data[20], i_data[52], i_data[12], i_data[44], i_data[4], i_data[36],
    i_data[29], i_data[61], i_data[21], i_data[53], i_data[13], i_data[45], i_data[5], i_data[37],
    i_data[30], i_data[62], i_data[22], i_data[54], i_data[14], i_data[46], i_data[6], i_data[38],
    i_data[31], i_data[63], i_data[23], i_data[55], i_data[15], i_data[47], i_data[7], i_data[39]
  };
endmodule

`default_nettype wire
