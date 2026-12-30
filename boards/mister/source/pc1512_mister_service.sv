// SPDX-License-Identifier: GPL-3.0-or-later
// Service-clock top. Observation counters are left unconnected. The board
// top (pc1512_mister) adds the PLLs and the SDRAM pads.
module pc1512_mister_service #(parameter bit BOARD_TIME=1)(
 input wire [64:0] host_time, // RTC of hps_io
 input wire memory_clk,
 input wire clk,cold_reset,input wire [1:0] font_quadrant,
 `include "pc1512_mister_host.vh"
 output wire signed [15:0] audio_pcm,output wire [14:0] bios_bytes,output wire [15:0] status_menumask,
 input wire uart_sin,uart_cts_n,uart_dsr_n,uart_ri_n,uart_dcd_n,
 output wire uart_sout,uart_dtr_n,uart_rts_n,uart_out1_n,uart_out2_n,
 input wire parallel_busy,parallel_ack_n,parallel_paper_out,parallel_selected,parallel_error_n,
 input wire [3:0] parallel_control_asserted,input wire [2:0] parallel_link_value,
 output wire [7:0] parallel_data,output wire parallel_strobe_n,parallel_autofeed_n,parallel_init_n,parallel_select_n,
 output wire speaker,audio_dac,video_ce,hsync_n,vsync_n,csync_n,tv_blank,output wire [5:0] red,green,blue,
 output wire bios_ready,font_ready,management_error,fdc_media_present,cpu_reset,fault,halted,video_error,initialized,
 output wire [1:0] font_configuration,output wire [2:0] bios_language_links,
 output wire scandoubler_disable,csync_disable,
 output wire [9:0] beam_x, output wire [8:0] beam_y,
 output wire [12:0] sd_address,output wire [1:0] sd_bank,
 output wire sd_cs_n,sd_ras_n,sd_cas_n,sd_we_n,sd_cke,output wire [1:0] sd_dqm,
 output wire [15:0] dq_o,output wire dq_oe,input wire [15:0] dq_i,
 output wire midi_tx,midi_active,input wire midi_rx
);
 wire underflow,deadline_missed,word_miss;
 assign video_error=underflow||deadline_missed||word_miss;
 wire x_valid,x_ready,x_rsp_ready;reg x_reply;
 wire dma_dev_valid,dma_dev_rsp_ready;reg dma_reply;
 assign x_ready=!x_reply;
 always @(posedge clk)begin
  if(cold_reset)begin x_reply<=0;dma_reply<=0;end
  else begin
   if(x_reply && x_rsp_ready)x_reply<=0;
   if(x_valid && x_ready)x_reply<=1;
   if(dma_reply && dma_dev_rsp_ready)dma_reply<=0;
   if(dma_dev_valid && !dma_reply)dma_reply<=1;
  end
 end
 pc1512_mister_core #(.BOARD_TIME(BOARD_TIME)) managed(.host_time(host_time),.memory_clk(memory_clk),
  .clk(clk),.cold_reset(cold_reset),.font_quadrant(font_quadrant),.initialized(initialized),.font_configuration(font_configuration),.bios_language_links(bios_language_links),.scandoubler_disable(scandoubler_disable),.csync_disable(csync_disable),
  .host_status(host_status),
  .host_reset(host_reset),
  .host_focus(host_focus),
  .ioctl_download(ioctl_download),
  .ioctl_wr(ioctl_wr),
  .ioctl_index(ioctl_index),
  .ioctl_dout(ioctl_dout),
  .ioctl_addr(ioctl_addr),
  .ioctl_wait(ioctl_wait),
  .img_mounted(img_mounted),
  .sd_ack(sd_ack),
  .img_readonly(img_readonly),
  .img_size(img_size),
  .sd_rd(sd_rd),
  .sd_wr(sd_wr),
  .sd_lba(sd_lba),
  .sd_buff_addr(sd_buff_addr),
  .sd_buff_dout(sd_buff_dout),
  .sd_buff_wr(sd_buff_wr),
  .sd_buff_din(sd_buff_din),
  .ps2_key(ps2_key),
  .ps2_mouse(ps2_mouse),
  .joystick_0(joystick_0),
  .joystick_1(joystick_1),
  .audio_pcm(audio_pcm),.bios_bytes(bios_bytes),.status_menumask(status_menumask),
  .intr_pin(1'b0),.nmi_pin(1'b0),.test_pin(1'b0),.pic_irq_external(8'b0),
  .dma_dreq(4'b0),.dma_eop_n(1'b1),.dma_dev_valid(dma_dev_valid),.dma_dev_ready(!dma_reply),.dma_dev_rsp_valid(dma_reply),.dma_dev_rsp_ready(dma_dev_rsp_ready),.dma_dev_rdata(8'hff),.dma_dev_error(1'b1),
  .keyboard_external_clock(1'b1),.keyboard_external_data(1'b1),
  .x_valid(x_valid),.x_ready(x_ready),.x_rsp_valid(x_reply),.x_rsp_ready(x_rsp_ready),.x_rdata(8'hff),.x_error(1'b1),
  .uart_sin(uart_sin),
  .uart_cts_n(uart_cts_n),
  .uart_dsr_n(uart_dsr_n),
  .uart_ri_n(uart_ri_n),
  .uart_dcd_n(uart_dcd_n),
  .uart_sout(uart_sout),
  .uart_dtr_n(uart_dtr_n),
  .uart_rts_n(uart_rts_n),
  .uart_out1_n(uart_out1_n),
  .uart_out2_n(uart_out2_n),
  .parallel_busy(parallel_busy),
  .parallel_ack_n(parallel_ack_n),
  .parallel_paper_out(parallel_paper_out),
  .parallel_selected(parallel_selected),
  .parallel_error_n(parallel_error_n),
  .parallel_control_asserted(parallel_control_asserted),
  .parallel_link_value(parallel_link_value),
  .parallel_data(parallel_data),
  .parallel_strobe_n(parallel_strobe_n),
  .parallel_autofeed_n(parallel_autofeed_n),
  .parallel_init_n(parallel_init_n),
  .parallel_select_n(parallel_select_n),
  .speaker(speaker),.audio_dac(audio_dac),
  .video_ce(video_ce),
  .hsync_n(hsync_n),
  .vsync_n(vsync_n),
  .csync_n(csync_n),
  .tv_blank(tv_blank),
  .hpos(beam_x),.vpos(beam_y),
  .red(red),
  .green(green),
  .blue(blue),
  .bios_ready(bios_ready),.font_ready(font_ready),
  .management_error(management_error),
  .fdc_media_present(fdc_media_present),
  .cpu_reset(cpu_reset),
  .fault(fault),
  .halted(halted),
  .underflow(underflow),
  .deadline_missed(deadline_missed),
  .word_miss(word_miss),
  .sd_address(sd_address),
  .sd_bank(sd_bank),
  .sd_cs_n(sd_cs_n),
  .sd_ras_n(sd_ras_n),
  .sd_cas_n(sd_cas_n),
  .sd_we_n(sd_we_n),
  .sd_cke(sd_cke),
  .sd_dqm(sd_dqm),
  .dq_o(dq_o),
  .dq_oe(dq_oe),
  .dq_i(dq_i),.midi_tx(midi_tx),.midi_active(midi_active),.midi_rx(midi_rx));
endmodule
