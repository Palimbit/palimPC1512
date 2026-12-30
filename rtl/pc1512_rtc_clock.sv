// SPDX-License-Identifier: GPL-3.0-or-later
// Exact nominal 32768Hz service enable. Independent of CPU/reset/READY.
module pc1512_rtc_clock(input wire clk,output wire tick32768);
 reg [18:0] phase;
 initial phase=0;
 wire [19:0] sum={1'b0,phase}+20'd256;
 assign tick32768=sum>=20'd375000;
 always @(posedge clk)phase<=19'(tick32768 ? sum-20'd375000:sum);
endmodule
