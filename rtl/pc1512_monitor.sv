// SPDX-License-Identifier: GPL-3.0-or-later
// PC-CM digital palette passthrough / PC-MM 16-level luminance.
// Input is the unmodified pc1512_rgb_scart palette BEFORE the FPGA OSD.
// TR1 1.11: Y=8*I+4*G+2*R+B. No CRT gamma/phosphor calibration is claimed.
module pc1512_monitor(
 input wire clk,reset,requested_mono,video_ce,vsync_n,
 input wire [5:0] r_in,g_in,b_in,
 output wire [5:0] red,green,blue,output reg active_mono
);
 // Apply only in vertical sync; guest scan timing and OSD are untouched.
 always @(posedge clk)
  if(reset)active_mono<=0;
  else if(video_ce && !vsync_n)active_mono<=requested_mono;
 // Recover the RGBI bits from the transport's two-bit/channel expansion.
 // Its brown correction makes G=01 instead of 10 for IRGB=6.
 wire intensity=r_in[4];
 wire green_bit=g_in[5] | (g_in[4] & !intensity);
 wire [3:0] level={intensity,green_bit,r_in[5],b_in[5]};
 // Monotonic 4-to-6-bit expansion, with black 0 and white 63.
 wire [5:0] grey={level,level[3:2]};
 assign red=active_mono ? grey:r_in;
 assign green=active_mono ? grey:g_in;
 assign blue=active_mono ? grey:b_in;
endmodule
