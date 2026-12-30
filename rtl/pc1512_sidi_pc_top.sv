// SPDX-License-Identifier: GPL-3.0-or-later
// SiDi board top. The CPU owns the bus; there are no test masters.
module pc1512_sidi_pc_top(
 input wire CLOCK_27,SPI_SCK,SPI_DI,SPI_SS2,SPI_SS3,CONF_DATA0,
 inout wire SPI_DO,input wire UART_RXD,output wire UART_TXD,
 output wire [12:0] SDRAM_A,output wire [1:0] SDRAM_BA,
 output wire SDRAM_nCS,SDRAM_nRAS,SDRAM_nCAS,SDRAM_nWE,SDRAM_CKE,SDRAM_CLK,SDRAM_DQML,SDRAM_DQMH,
 inout wire [15:0] SDRAM_DQ,
 output wire [5:0] VGA_R,VGA_G,VGA_B,output wire VGA_HS,VGA_VS,LED,AUDIO_L,AUDIO_R
);
 wire clk,forwarded,locked,memory_clk,memory_capture_clk;
 pc1512_sidi_pll pll(.clock_27(CLOCK_27),.service(clk),.forwarded(forwarded),.locked(locked),.memory_clk(memory_clk),.capture_clk(memory_capture_clk));
 reg [2:0] release_pipe=0;
 always @(posedge clk or negedge locked)
  if(!locked)release_pipe<=0;else release_pipe<={release_pipe[1:0],1'b1};
 wire cold_reset=!release_pipe[2];
 wire [15:0] dq_o,dq_i;wire dq_oe;wire [1:0] sd_dqm;
 pc1512_sdram_phy phy(.clk(memory_capture_clk),.forwarded(forwarded),.dq_o(dq_o),.dq_oe(dq_oe),.dq_i(dq_i),.SDRAM_DQ(SDRAM_DQ),.SDRAM_CLK(SDRAM_CLK));
 assign SDRAM_DQML=sd_dqm[0];assign SDRAM_DQMH=sd_dqm[1];
 /* verilator lint_off UNUSEDSIGNAL */ wire miso,initialized,bios_ready,font_ready,management_error,fault,speaker,video_error,audio_dac; /* verilator lint_on UNUSEDSIGNAL */
 wire [1:0] font_configuration;
 wire [2:0] bios_language_links;
 wire native_ce,native_hs,native_vs,tv_mode,separate_sync;
 wire [5:0] native_r,native_g,native_b;
 // Return no core ID until SDRAM is initialized. Native ARM probes precede ROM
 // upload. MISO is shared with SD, so every unselected cycle is high impedance.
 assign SPI_DO=!cold_reset && initialized && (!SPI_SS2 || !SPI_SS3 || !CONF_DATA0) ? miso:1'bz;
 pc1512_sidi_service system(.memory_clk(memory_clk),
  .clk(clk),.cold_reset(cold_reset),.font_quadrant(font_configuration),.font_configuration(font_configuration),.bios_language_links(bios_language_links),
  .spi_sck(SPI_SCK),.spi_mosi(SPI_DI),.spi_ss2_n(SPI_SS2),.spi_ss3_n(SPI_SS3),
  // The service calls this select ss4; on the SiDi it is CONF_DATA0, not SPI_SS4.
  .spi_ss4_n(CONF_DATA0),.spi_miso(miso),
  .uart_sin(UART_RXD),.uart_sout(UART_TXD),.uart_cts_n(1'b1),.uart_dsr_n(1'b1),.uart_ri_n(1'b1),.uart_dcd_n(1'b1),
  // No parallel connector or modem-control pins on this SiDi board profile.
  // Guest registers/loopback remain; external lines have explicit idle levels.
  .parallel_busy(1'b0),.parallel_ack_n(1'b1),.parallel_paper_out(1'b0),.parallel_selected(1'b1),.parallel_error_n(1'b1),
  .parallel_control_asserted(4'b0),.parallel_link_value(bios_language_links),
  .speaker(speaker),.audio_dac(audio_dac),.bios_ready(bios_ready),.font_ready(font_ready),.management_error(management_error),.fault(fault),.video_error(video_error),.initialized(initialized),
  .video_ce(native_ce),.hsync_n(native_hs),.vsync_n(native_vs),.csync_n(),
  .red(native_r),.green(native_g),.blue(native_b),.scandoubler_disable(tv_mode),.csync_disable(separate_sync),
  .sd_address(SDRAM_A),.sd_bank(SDRAM_BA),.sd_cs_n(SDRAM_nCS),.sd_ras_n(SDRAM_nRAS),.sd_cas_n(SDRAM_nCAS),.sd_we_n(SDRAM_nWE),.sd_cke(SDRAM_CKE),.sd_dqm(sd_dqm),.dq_o(dq_o),.dq_oe(dq_oe),.dq_i(dq_i));
 wire pixel_clk,pixel_locked;
 pc1512_uniform_pixel_clock pixel_clock(.clock_27(CLOCK_27),.pixel_clk(pixel_clk),.locked(pixel_locked));
 // Both line rates leave through the line buffer at the 28.636 MHz pixel
 // clock: 15 kHz sends each line once with a pixel every second clock, with
 // composite sync unless separate sync is selected; 31 kHz sends it twice.
 pc1512_video_uniform video_output(.clk(clk),.pixel_clk(pixel_clk),.reset(cold_reset || !pixel_locked),
  .single_request(tv_mode),.composite_request(tv_mode && !separate_sync),.de_in(1'b0),
  .ce_in(native_ce),.hs_in(native_hs),.vs_in(native_vs),.r_in(native_r),.g_in(native_g),.b_in(native_b),
  .overflow(),.underflow(),.blank_repeats(),.blank_skips(),.de_out(),.ce_out(),.hs_out(VGA_HS),.vs_out(VGA_VS),.red(VGA_R),.green(VGA_G),.blue(VGA_B));
 assign AUDIO_L=audio_dac && !cold_reset;assign AUDIO_R=audio_dac && !cold_reset;
 reg [23:0] heartbeat;
 always @(posedge clk)if(cold_reset)heartbeat<=0;else heartbeat<=heartbeat+1'b1;
 // Keep startup/transition VDU underflow separate from fatal CPU/host faults.
 assign LED=(fault || management_error) ? heartbeat[22]:!(bios_ready && font_ready);
endmodule
