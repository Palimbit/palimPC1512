// SPDX-License-Identifier: GPL-3.0-or-later
// Video output pixel clock: 27 MHz * 35/33 = 28.636364 MHz, from a PLL of its
// own. ALTPLL chooses a legal VCO/post-divider combination.
module pc1512_uniform_pixel_clock(input wire clock_27,output wire pixel_clk,locked);
 /* verilator lint_off UNUSEDSIGNAL */ wire [4:0] clocks; /* verilator lint_on UNUSEDSIGNAL */
 altpll #(.inclk0_input_frequency(37037),.intended_device_family("Cyclone IV E"),
  .operation_mode("NORMAL"),.compensate_clock("CLK0"),.pll_type("AUTO"),
  .clk0_multiply_by(35),.clk0_divide_by(33),.clk0_duty_cycle(50),.clk0_phase_shift("0"),
  .port_inclk0("PORT_USED"),.port_inclk1("PORT_UNUSED"),.port_areset("PORT_UNUSED"),
  .port_clk0("PORT_USED"),.port_locked("PORT_USED"),.width_clock(5)) video_pll(
  .inclk({1'b0,clock_27}),.areset(1'b0),.clkena(6'b111111),.extclkena(4'b1111),
  .fbin(1'b1),.clkswitch(1'b0),.scanclk(1'b0),.scanaclr(1'b0),.scanclkena(1'b0),
  .scanread(1'b0),.scanwrite(1'b0),.scandata(1'b0),.phasecounterselect(4'b0),
  .phaseupdown(1'b0),.phasestep(1'b0),.configupdate(1'b0),.pllena(1'b1),.pfdena(1'b1),.clk(clocks),.locked(locked));
 assign pixel_clk=clocks[0];
endmodule
