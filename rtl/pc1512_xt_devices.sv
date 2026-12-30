// SPDX-License-Identifier: GPL-3.0-or-later
// Expansion bus: the XT fixed disk adapter and the JTOPL2 FM chip.
// This is an optional compatible expansion, not the Amstrad SASI adapter.
module pc1512_xt_devices(
 input wire clk,reset,hd_enabled,hd_present,hd_protected,input wire [31:0] hd_sectors,input wire [1:0] hd_type,
 input wire disk_fast,
 input wire fm_enabled,speaker_enabled,speaker,output wire audio_dac,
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
 wire fm_port=io_address[9:1]==9'h1c4;
 wire selected_hd=hd_port && hd_enabled;
 wire selected_empty=hd_port && !hd_enabled;
 wire selected_pass=!hd_port && !fm_port;
 wire hd_ready,hd_reply,hd_reply_ready,fm_ready,fm_reply;wire [7:0] hd_data,fm_data;
 reg empty_reply;
 assign io_ready=selected_hd ? hd_ready:fm_port ? fm_ready:selected_empty ? !empty_reply:pass_ready;
 assign io_rsp_valid=selected_hd ? hd_reply:fm_port ? fm_reply:selected_empty ? empty_reply:pass_rsp_valid;
 assign io_rdata=selected_hd ? hd_data:fm_port ? fm_data:selected_empty ? 8'hff:pass_rdata;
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
 assign pass_dma_valid=dma_valid && !hd_dma;assign pass_dma_rsp_ready=dma_rsp_ready && !hd_dma;
 assign dma_ready=hd_dma ? hd_dma_ready:pass_dma_ready;
 assign dma_rsp_valid=hd_dma ? hd_dma_reply:pass_dma_rsp_valid;
 assign dma_rdata=hd_dma ? hd_dma_data:pass_dma_rdata;
 assign dma_error=!hd_dma && pass_dma_error;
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
 pc1512_audio_budget_probe mixer(.clk(clk),.reset(reset),.fm_enable(fm_enabled),
  .speaker_enable(speaker_enabled),.speaker(speaker),.fm_sample(fm_sample),.drive_sample(drive_sample),.mixed_probe(),.dac(audio_dac));
endmodule
