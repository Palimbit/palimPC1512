// SPDX-License-Identifier: GPL-3.0-or-later
// Character generator: the runtime-loaded font RAM (pc1512_runtime_font).
// The character data is supplied by the user and is not embedded in the RBF.
module pc1512_font_rom(
 input wire clk,reset,fetch,input wire[1:0]quadrant,input wire[7:0]character,input wire[2:0]row,output wire[7:0]bits,
 input wire load_start,load_finish,load_abort,load_valid,load_wide,
 input wire [26:0]load_address,input wire[15:0]load_data,
 output wire ready,error,busy
);
 pc1512_runtime_font payload(.*);
endmodule
