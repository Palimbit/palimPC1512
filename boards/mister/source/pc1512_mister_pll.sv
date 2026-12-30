// SPDX-License-Identifier: GPL-3.0-or-later
// Cyclone V, 50 MHz reference. The SDRAM runs at 48 MHz.
module pll(input wire refclk,rst,output wire outclk_0,outclk_1,outclk_2,outclk_3,locked);
 pll_0002 pll_inst(.*);
endmodule
module pll_0002(input wire refclk,rst,output wire outclk_0,outclk_1,outclk_2,outclk_3,locked);
 altera_pll #(.fractional_vco_multiplier("false"),.reference_clock_frequency("50.0 MHz"),
  .operation_mode("direct"),.number_of_clocks(3),
  .output_clock_frequency0("48.0 MHz"),.phase_shift0("0 ps"),.duty_cycle0(50),
  // Delay both SDRAM edges by six PLL phase steps. This gives the
  // command/mask pins more setup time while preserving the read phase.
  .output_clock_frequency1("48.0 MHz"),.phase_shift1("8594 ps"),.duty_cycle1(50),
  .output_clock_frequency2("48.0 MHz"),.phase_shift2("5990 ps"),.duty_cycle2(50),
  .pll_type("General"),.pll_subtype("General")) altera_pll_i(
  .refclk(refclk),.rst(rst),.outclk({outclk_2,outclk_1,outclk_0}),
  .locked(locked),.fbclk(1'b0),.fboutclk());
 assign outclk_3=outclk_0;
endmodule
// Pixel clock for the video output: 50 MHz * 63 / 2 / 55 = 28.636364 MHz,
// twice the 14.318182 MHz dot clock. Integer M/N/C, no fractional VCO.
// The pll|pll_inst|altera_pll_i hierarchy puts it in the framework's clock
// group of the core PLL.
module pc1512_mister_pixel_clock(input wire refclk,output wire pixel_clk,locked);
 pc1512_mister_pixel_pll pll(.refclk(refclk),.rst(1'b0),.outclk_0(pixel_clk),.locked(locked));
endmodule
module pc1512_mister_pixel_pll(input wire refclk,rst,output wire outclk_0,locked);
 pc1512_mister_pixel_pll_0002 pll_inst(.*);
endmodule
module pc1512_mister_pixel_pll_0002(input wire refclk,rst,output wire outclk_0,locked);
 altera_pll #(.fractional_vco_multiplier("false"),.reference_clock_frequency("50.0 MHz"),
  .operation_mode("direct"),.number_of_clocks(1),
  .output_clock_frequency0("28.636363 MHz"),.phase_shift0("0 ps"),.duty_cycle0(50),
  .pll_type("General"),.pll_subtype("General")) altera_pll_i(
  .refclk(refclk),.rst(rst),.outclk(outclk_0),
  .locked(locked),.fbclk(1'b0),.fboutclk());
endmodule
