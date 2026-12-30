// SPDX-License-Identifier: GPL-3.0-or-later
// Amstrad keyboard: palim_amstrad_xt_keyboard from palimPCPeripherals.
module pc1512_keyboard(
 input wire clk,cold_reset,attached,clock_enable,data_enable,ack,
 input wire event_valid,output wire event_ready,input wire [6:0] event_code,input wire event_pressed,
 input wire [5:0] joystick,input wire [1:0] mouse_buttons,
 output wire clock_release,data_release,output wire qualified_reset,
 output wire [31:0] transmitted,output wire [3:0] queued,output wire input_error
);
 palim_amstrad_xt_keyboard peripheral(.*);
endmodule
