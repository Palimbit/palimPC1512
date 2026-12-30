// SPDX-License-Identifier: GPL-3.0-or-later
// Amstrad mouse ports: palim_amstrad_xt_mouse from palimPCPeripherals.
module pc1512_mouse(
 input wire clk,bus_reset,system_reset,
 input wire x_step,x_positive,y_step,y_positive,
 input wire valid,output wire ready,input wire write,input wire [1:0] address,
 output wire rsp_valid,input wire rsp_ready,output wire [7:0] rdata,output wire error,
 output wire [7:0] x_count,y_count,output wire [31:0] operations
);
 palim_amstrad_xt_mouse peripheral(.*);
endmodule
