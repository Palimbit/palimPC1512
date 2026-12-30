// SPDX-License-Identifier: GPL-3.0-or-later
// Video to the framework at the 28.636 MHz pixel clock. The line buffer sends
// each VDU line once with a pixel every second clock (15.7 kHz) or twice with
// a pixel every clock (31.5 kHz), with the same 912-pixel line either way.
// The line rate follows the framework: 31.5 kHz when forced_scandoubler is set.
module pc1512_mister_analog(
 input wire clk,pixel_clk,reset,
 input wire forced_scandoubler,
 input wire ce_in,hs_in,vs_in,de_in,
 /* verilator lint_off UNUSEDSIGNAL */ input wire [7:0] red_in,green_in,blue_in, /* verilator lint_on UNUSEDSIGNAL */
 output wire ce,hs,vs,de,
 output wire [7:0] red,green,blue,
 output wire line_double
);
 assign line_double=forced_scandoubler;
 wire hs_n,vs_n;
 wire [5:0] r,g,b;
 pc1512_video_uniform #(.STORE_DE(1)) line_buffer(.clk(clk),.pixel_clk(pixel_clk),.reset(reset),
  .single_request(!line_double),.composite_request(1'b0),
  .ce_in(ce_in),.hs_in(!hs_in),.vs_in(!vs_in),.de_in(de_in),
  .r_in(red_in[7:2]),.g_in(green_in[7:2]),.b_in(blue_in[7:2]),
  .hs_out(hs_n),.vs_out(vs_n),.de_out(de),.ce_out(ce),.red(r),.green(g),.blue(b),
  .overflow(),.underflow(),.blank_repeats(),.blank_skips());
 assign hs=!hs_n;assign vs=!vs_n;
 assign red={r,r[5:4]};assign green={g,g[5:4]};assign blue={b,b[5:4]};
endmodule
