// SPDX-License-Identifier: GPL-3.0-or-later
// 1.8432 MHz serial clock enable: palim_uart_clock48 from palimPCPeripherals.
module pc1512_uart_clock(input wire clk,reset,output wire tick1843);
 palim_uart_clock48 peripheral(.*);
endmodule
