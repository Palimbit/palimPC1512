// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 rtzor (Palimbit). See LICENSE.
// Whole-machine bench for the MiSTer build: the real hps_io of the framework,
// the complete PC1512 service and a command-level SDRAM model. It replaces
// only the physical top (PLL, pins, scaler), and mirrors its wiring.
`timescale 1ns/1ps
module pc1512_mister_boot_lab(
 input wire clk,memory_clk,cold_reset,warm_fixture,inject_error,host_file,host_uio,host_strobe,
 input wire [15:0] host_data,output wire [15:0] host_reply,output wire host_wait,host_wide,
 input wire [23:0] peek_address,output wire [15:0] peek_data,
 output wire initialized,bios_ready,font_ready,management_error,fault,cpu_reset,halted,video_error,
 output wire dma_fault,unsupported,output wire [19:0] fault_address,
 output wire video_ce,tv_blank,load_accept,load_write,output wire [3:0] sd_rd,sd_wr
);
 localparam CONF_STR="PC1512;;-,AMSTRAD PC1512;S0,IMG,Floppy A 160-360K;H0S1,IMG,Floppy B 720K;H1S2,HDFHD2,HD 10/20M;R[0],Reset PC;";
 wire hsync_n,vsync_n;
 wire [45:0] HPS_BUS;
 assign HPS_BUS[45:38]={1'b0,!vsync_n,clk,clk,video_ce,!tv_blank,!hsync_n,!vsync_n};
 assign HPS_BUS[35:33]={host_file,host_uio,host_strobe};assign HPS_BUS[31:16]=host_data;
 assign host_reply=HPS_BUS[15:0];assign host_wait=HPS_BUS[37];assign host_wide=HPS_BUS[32];
 wire [127:0] host_status;
 wire [15:0] status_menumask;
 wire [1:0] buttons;
 wire host_reset=host_status[0] || buttons[1];
 wire [10:0] ps2_key;
 wire [24:0] ps2_mouse;
 wire [31:0] joystick_0,joystick_1;
 wire ioctl_download,ioctl_wr,ioctl_wait;
 wire [15:0] ioctl_index,ioctl_dout;
 wire [26:0] ioctl_addr;
 wire [3:0] img_mounted,sd_ack;
 wire img_readonly;
 wire [63:0] img_size;
 wire [31:0] sd_lba,host_lba[4];
 wire [5:0] host_blocks[4];
 wire [15:0] sd_buff_din,host_din[4],sd_buff_dout;
 wire [12:0] sd_buff_addr;
 wire sd_buff_wr;
 assign host_lba[0]=sd_lba;assign host_blocks[0]=0;assign host_din[0]=sd_buff_din;
 assign host_lba[1]=sd_lba;assign host_blocks[1]=0;assign host_din[1]=sd_buff_din;
 assign host_lba[2]=sd_lba;assign host_blocks[2]=0;assign host_din[2]=sd_buff_din;
 assign host_lba[3]=sd_lba;assign host_blocks[3]=0;assign host_din[3]=sd_buff_din;
 wire [35:0] ext_bus;assign ext_bus[32]=0;
 hps_io #(.CONF_STR(CONF_STR),.VDNUM(4),.WIDE(1)) hps_io(
  .clk_sys(clk),.HPS_BUS(HPS_BUS),.EXT_BUS(ext_bus),.status(host_status),.buttons(buttons),
  .ps2_key(ps2_key),.ps2_mouse(ps2_mouse),.joystick_0(joystick_0),.joystick_1(joystick_1),
  .ioctl_download(ioctl_download),.ioctl_wr(ioctl_wr),.ioctl_wait(ioctl_wait),
  .ioctl_index(ioctl_index),.ioctl_addr(ioctl_addr),.ioctl_dout(ioctl_dout),
  .img_mounted(img_mounted),.img_readonly(img_readonly),.img_size(img_size),
  .sd_rd(sd_rd),.sd_wr(sd_wr),.sd_ack(sd_ack),.sd_lba(host_lba),.sd_blk_cnt(host_blocks),
  .sd_buff_addr(sd_buff_addr),.sd_buff_dout(sd_buff_dout),.sd_buff_wr(sd_buff_wr),.sd_buff_din(host_din),
  .status_in(128'b0),.status_set(1'b0),.status_menumask(status_menumask),.info_req(1'b0),.info(8'b0),
  .ioctl_upload_req(1'b0),.ioctl_upload_index(8'b0),.ioctl_din(16'b0),.new_vmode(1'b0),.video_rotated(1'b0));

 wire [12:0] native_address;wire [1:0] native_mask;
 wire [15:0] dq_o,dq_i;wire dq_oe;
 wire [1:0] SDRAM_BA;
 wire SDRAM_nCS,SDRAM_nRAS,SDRAM_nCAS,SDRAM_nWE,SDRAM_CKE;
 wire [14:0] bios_bytes;
 wire [1:0] font_configuration;
 wire [2:0] bios_language_links;
 wire [9:0] beam_x;wire [8:0] beam_y;
 wire [5:0] red,green,blue;
 wire signed [15:0] audio_pcm;
 pc1512_mister_service service(.host_time(65'b0),.memory_clk(memory_clk),.clk(clk),.cold_reset(cold_reset),
  .status_menumask(status_menumask),
  .font_quadrant(font_configuration),.font_configuration(font_configuration),.bios_language_links(bios_language_links),
  .host_status(host_status),.host_reset(host_reset),.host_focus(1'b0),
  .ioctl_download(ioctl_download),.ioctl_wr(ioctl_wr),.ioctl_index(ioctl_index),.ioctl_dout(ioctl_dout),
  .ioctl_addr(ioctl_addr),.ioctl_wait(ioctl_wait),.img_mounted(img_mounted),.sd_ack(sd_ack),
  .img_readonly(img_readonly),.img_size(img_size),.sd_rd(sd_rd),.sd_wr(sd_wr),.sd_lba(sd_lba),
  .sd_buff_addr(sd_buff_addr),.sd_buff_dout(sd_buff_dout),.sd_buff_wr(sd_buff_wr),.sd_buff_din(sd_buff_din),
  .ps2_key(ps2_key),.ps2_mouse(ps2_mouse),.joystick_0(joystick_0),.joystick_1(joystick_1),
  .uart_sin(1'b1),.uart_cts_n(1'b1),.uart_dsr_n(1'b1),.uart_ri_n(1'b1),.uart_dcd_n(1'b1),
  .parallel_busy(1'b0),.parallel_ack_n(1'b1),.parallel_paper_out(1'b0),.parallel_selected(1'b1),.parallel_error_n(1'b1),
  .parallel_control_asserted(4'b0),.parallel_link_value(bios_language_links),
  .bios_ready(bios_ready),.font_ready(font_ready),.bios_bytes(bios_bytes),.management_error(management_error),
  .fault(fault),.cpu_reset(cpu_reset),.halted(halted),
  .initialized(initialized),.video_error(video_error),.audio_pcm(audio_pcm),
  .video_ce(video_ce),.hsync_n(hsync_n),.vsync_n(vsync_n),.tv_blank(tv_blank),.red(red),.green(green),.blue(blue),
  .beam_x(beam_x),.beam_y(beam_y),
  .sd_address(native_address),.sd_bank(SDRAM_BA),.sd_cs_n(SDRAM_nCS),.sd_ras_n(SDRAM_nRAS),
  .sd_cas_n(SDRAM_nCAS),.sd_we_n(SDRAM_nWE),.sd_cke(SDRAM_CKE),.sd_dqm(native_mask),
  .dq_o(dq_o),.dq_oe(dq_oe),.dq_i(dq_i),.midi_tx(),.midi_active(),.midi_rx(1'b1));

 sdram_command_model #(.CLOCK_MHZ(48)) ram(.clk(memory_clk),.reset(cold_reset),
   .a(native_address),.ba(SDRAM_BA),.cs_n(SDRAM_nCS),.ras_n(SDRAM_nRAS),.cas_n(SDRAM_nCAS),
   .we_n(SDRAM_nWE),.cke(SDRAM_CKE),.dqm(native_mask),.dq_o(dq_o),.dq_oe(dq_oe),.dq_i(dq_i),
   .refreshes(),.reads(),.writes(),.max_refresh_gap());
 assign peek_data=ram.memory[peek_address];
 // The BIOS skips its long memory test when it finds the warm-boot mark at 0472h.
 always @(posedge clk) if(cold_reset && warm_fixture) ram.memory[24'h000239]=16'h1234;
 // An error of the bus, for the bench that clears it with a reset.
 always @(inject_error)if(inject_error)force service.managed.core.cx_error=1'b1;else release service.managed.core.cx_error;
 assign fault_address=service.managed.core.fault_address;
 assign dma_fault=service.managed.core.dma_fault;
 assign unsupported=service.managed.core.unsupported;
 assign load_accept=service.managed.load_valid && service.managed.load_ready;
 assign load_write=service.managed.load_write;
endmodule
