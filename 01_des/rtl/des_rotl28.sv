`timescale 1ns/1ps
`default_nettype none

// SHIFT is an elaboration-time constant, 1 or 2. No variable shifter.
module des_rotl28 #(parameter SHIFT = 1) (
  input  logic [27:0] i_data,

  output logic [27:0] o_data
);
  assign o_data = {i_data[27-SHIFT:0], i_data[27:28-SHIFT]};
endmodule

`default_nettype wire
