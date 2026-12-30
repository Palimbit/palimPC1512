// SPDX-License-Identifier: GPL-3.0-or-later
// Keyboard serial receiver: palim_amstrad_xt_keyboard_rx from palimPCPeripherals.
module pc1512_keyboard_rx(
 input wire clk,reset,enabled,clock_pin,data_pin,
 output wire valid,input wire ready,output wire [7:0] data,output wire [31:0] received
);
 palim_amstrad_xt_keyboard_rx peripheral(.*);
endmodule
