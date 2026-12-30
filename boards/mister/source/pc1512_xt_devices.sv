// SPDX-License-Identifier: GPL-3.0-or-later
// Expansion bus: the XT fixed disk adapter and the JTOPL2 FM chip.
// This is an optional compatible expansion, not the Amstrad SASI adapter.
// MiSTer only: the sound cards on the same bus. sound_mode 0 is no card, 1
// an AdLib (OPL2 at 388h-389h), 2 or 3 a Sound Blaster 2.0: its DSP
// (pc1512_mister_sound_blaster) at base+6/A/C/E, base 220h or 240h, its FM
// at base+8/9 and 388h-389h, both on the one OPL2 of pc1512_adlib; 8-bit
// DMA on channel 1 only, IRQ 7, 5 or 3 (sb_irq_select 0, 1, 2; 3 is 7).
// The C/MS chips at base+0..3 are not fitted. An MPU-401 hook at 330h
// (pc1512_mister_mpu401) interrupts on IRQ 3 when it is built in.
module pc1512_xt_devices(
 input wire clk,reset,hd_enabled,hd_present,hd_protected,input wire [31:0] hd_sectors,input wire [1:0] hd_type,
 input wire disk_fast,
 input wire fm_enabled,speaker_enabled,speaker,output wire audio_dac,output wire signed [15:0] audio_pcm,
 input wire power_reset,input wire [1:0] sound_mode,input wire sb_base_240,input wire [1:0] sb_irq_select,input wire dsp_image_201,mpu_enabled,
 input wire dsp_load_hold,dsp_load_start,dsp_load_write,dsp_load_finish,input wire [12:0] dsp_load_addr,input wire [7:0] dsp_load_data,
 output wire dsp_image_valid,dsp_load_error,output wire [7:0] sound_irq,output wire [3:0] sound_drq,
 output wire midi_tx,midi_active,input wire midi_rx,
 input wire signed [10:0] drive_sample,output wire hd_seek_event,
 input wire io_valid,output wire io_ready,input wire io_write,input wire [15:0] io_address,input wire [7:0] io_wdata,
 output wire io_rsp_valid,input wire io_rsp_ready,output wire [7:0] io_rdata,output wire io_error,
 output wire pass_valid,input wire pass_ready,output wire pass_write,output wire [15:0] pass_address,output wire [7:0] pass_wdata,
 input wire pass_rsp_valid,output wire pass_rsp_ready,input wire [7:0] pass_rdata,input wire pass_error,
 input wire dma_valid,output wire dma_ready,input wire dma_write,input wire [1:0] dma_channel,input wire [7:0] dma_wdata,
 output wire dma_rsp_valid,input wire dma_rsp_ready,output wire [7:0] dma_rdata,output wire dma_error,input wire dma_tc,dma_eop_n,
 output wire pass_dma_valid,input wire pass_dma_ready,output wire pass_dma_rsp_ready,input wire pass_dma_rsp_valid,input wire [7:0] pass_dma_rdata,input wire pass_dma_error,
 output wire hd_irq5,hd_drq3,hd_fault,
 output wire media_valid,input wire media_ready,output wire media_write,output wire [31:0] media_lba,
 output wire [8:0] media_offset,output wire [7:0] media_wdata,input wire media_rsp_valid,output wire media_rsp_ready,
 input wire [7:0] media_rdata,input wire [2:0] media_error
);
 wire hd_port=io_address[9:2]==8'hc8;
 wire sb_on=sound_mode==2'd2;
 wire [5:0] sb_page=sb_base_240 ? 6'h24:6'h22;
 wire fm_port=io_address[9:1]==9'h1c4 || (sb_on && io_address[9:4]==sb_page && io_address[3:1]==3'b100);
 wire sb_port,mpu_port;
 wire selected_hd=hd_port && hd_enabled;
 wire selected_empty=hd_port && !hd_enabled;
 wire selected_pass=!hd_port && !fm_port && !sb_port && !mpu_port;
 wire hd_ready,hd_reply,hd_reply_ready,fm_ready,fm_reply;wire [7:0] hd_data,fm_data;
 wire sb_ready,sb_reply,mpu_ready,mpu_reply;wire [7:0] sb_data,mpu_data;
 reg empty_reply;
 assign io_ready=selected_hd ? hd_ready:fm_port ? fm_ready:sb_port ? sb_ready:mpu_port ? mpu_ready:selected_empty ? !empty_reply:pass_ready;
 assign io_rsp_valid=selected_hd ? hd_reply:fm_port ? fm_reply:sb_port ? sb_reply:mpu_port ? mpu_reply:selected_empty ? empty_reply:pass_rsp_valid;
 assign io_rdata=selected_hd ? hd_data:fm_port ? fm_data:sb_port ? sb_data:mpu_port ? mpu_data:selected_empty ? 8'hff:pass_rdata;
 assign io_error=selected_pass && pass_error;
 assign pass_valid=io_valid && selected_pass;assign pass_write=io_write;assign pass_address=io_address;assign pass_wdata=io_wdata;
 assign pass_rsp_ready=io_rsp_ready && selected_pass;assign hd_reply_ready=io_rsp_ready && selected_hd;
 always @(posedge clk)begin
  if(reset)empty_reply<=0;
  else begin
   if(empty_reply && io_rsp_ready)empty_reply<=0;
   if(io_valid && io_ready && selected_empty)empty_reply<=1;
  end
 end
 wire hd_dma=dma_channel==3 && hd_enabled;wire hd_dma_ready,hd_dma_reply,raw_irq,raw_drq;
 wire [7:0] hd_dma_data;
 // Channel 3 is the hard disk controller's; the Sound Blaster uses channel 1.
 wire sb_dma=sb_on && dma_channel==2'd1;
 wire sb_dma_ready,sb_dma_reply;wire [7:0] sb_dma_data;
 assign pass_dma_valid=dma_valid && !hd_dma && !sb_dma;assign pass_dma_rsp_ready=dma_rsp_ready && !hd_dma && !sb_dma;
 assign dma_ready=hd_dma ? hd_dma_ready:sb_dma ? sb_dma_ready:pass_dma_ready;
 assign dma_rsp_valid=hd_dma ? hd_dma_reply:sb_dma ? sb_dma_reply:pass_dma_rsp_valid;
 assign dma_rdata=hd_dma ? hd_dma_data:sb_dma ? sb_dma_data:pass_dma_rdata;
 assign dma_error=!hd_dma && !sb_dma && pass_dma_error;
 assign hd_irq5=hd_enabled && raw_irq;assign hd_drq3=hd_enabled && raw_drq;
 // disk_fast: Original or Fast drive mechanics for the controller below.
 palim_xt_fixed_disk #(.MEDIA_TIMEOUT_CLOCKS(96000000)) hd(
  .clk(clk),.fast(disk_fast),.reset(reset || !hd_enabled),
  .io_valid(io_valid && selected_hd),.io_ready(hd_ready),.io_write(io_write),.io_address(io_address[1:0]),.io_wdata(io_wdata),
  .io_rsp_valid(hd_reply),.io_rsp_ready(hd_reply_ready),.io_rdata(hd_data),
  .dma_valid(dma_valid && hd_dma),.dma_ready(hd_dma_ready),.dma_write(dma_write),.dma_wdata(dma_wdata),
  .dma_rsp_valid(hd_dma_reply),.dma_rsp_ready(dma_rsp_ready && hd_dma),.dma_rdata(hd_dma_data),
  .dma_tc(dma_tc && dma_channel==3),.dma_eop_n(dma_eop_n),.drq3(raw_drq),.irq5(raw_irq),
  .media_present(hd_present),.write_protected(hd_protected),.media_sectors(hd_sectors),.drive_type(hd_type),
  .media_valid(media_valid),.media_ready(media_ready),.media_write(media_write),.media_lba(media_lba),
  .media_offset(media_offset),.media_wdata(media_wdata),.media_rsp_valid(media_rsp_valid),.media_rsp_ready(media_rsp_ready),
  .media_rdata(media_rdata),.media_error(media_error),.media_fault(hd_fault),.status_probe(),.command_probe(),.seek_event(hd_seek_event));
 wire signed [15:0] fm_sample;
 pc1512_adlib adlib(.clk(clk),.reset(reset),.enabled(fm_enabled),
  .valid(io_valid && fm_port),.ready(fm_ready),.write(io_write),.address(io_address[0]),.wdata(io_wdata),
  .rsp_valid(fm_reply),.rsp_ready(io_rsp_ready && fm_port),.rdata(fm_data),.sample(fm_sample),.sample_valid(),
  .cen_probe(),.write_probe(),.reset_probe());
 wire sb_drq,sb_irq,mpu_irq;wire signed [15:0] sb_sample;
 pc1512_mister_sound_blaster #(.CLOCK_HZ(48000000)) blaster(.clk(clk),.power_reset(power_reset),.reset(reset),
  .enabled(sb_on),.base_240(sb_base_240),.image_201(dsp_image_201),
  .load_hold(dsp_load_hold),.load_start(dsp_load_start),.load_write(dsp_load_write),.load_finish(dsp_load_finish),
  .load_addr(dsp_load_addr),.load_data(dsp_load_data),.image_valid(dsp_image_valid),.load_error(dsp_load_error),
  .io_address(io_address[9:0]),.selected(sb_port),.io_valid(io_valid && sb_port && !hd_port && !fm_port),.io_write(io_write),.io_wdata(io_wdata),
  .io_ready(sb_ready),.io_rsp_valid(sb_reply),.io_rsp_ready(io_rsp_ready && sb_port),.io_rdata(sb_data),
  .drq(sb_drq),.dma_valid(dma_valid && sb_dma),.dma_write(dma_write),.dma_wdata(dma_wdata),.dma_ready(sb_dma_ready),
  .dma_rsp_valid(sb_dma_reply),.dma_rsp_ready(dma_rsp_ready && sb_dma),.dma_rdata(sb_dma_data),
  .irq(sb_irq),.pcm(sb_sample));
 assign sound_drq={2'b0,sb_on && sb_drq,1'b0};
 wire [7:0] sb_irq_line=sb_irq_select==1 ? 8'h20:sb_irq_select==2 ? 8'h08:8'h80;
 assign sound_irq=(sb_on && sb_irq ? sb_irq_line:8'h00) | {4'b0,mpu_irq,3'b0};
 pc1512_mister_mpu401 #(.CLOCK_HZ(48000000)) midi(.clk(clk),.reset(reset),.enabled(mpu_enabled),
  .io_address(io_address[9:0]),.selected(mpu_port),.io_valid(io_valid && mpu_port && !hd_port && !fm_port && !sb_port),
  .io_write(io_write),.io_wdata(io_wdata),.io_ready(mpu_ready),.io_rsp_valid(mpu_reply),.io_rsp_ready(io_rsp_ready && mpu_port),
  .io_rdata(mpu_data),.irq(mpu_irq),.midi_tx(midi_tx),.active(midi_active),.midi_rx(midi_rx));
 pc1512_mister_audio_mix mixer(.clk(clk),.reset(reset),.fm_enable(fm_enabled),
  .speaker_enable(speaker_enabled),.speaker(speaker),.fm_sample(fm_sample),.sb_sample(sb_sample),
  .drive_sample(drive_sample),.mixed(audio_pcm),.dac(audio_dac));
endmodule
