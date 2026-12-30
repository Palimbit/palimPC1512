// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 rtzor (Palimbit). See LICENSE.
// The MiSTer sound cards on the expansion bus (pc1512_xt_devices of the
// MiSTer board): decode of the AdLib and Sound Blaster ports on the one
// OPL2, the DSP image store, and the DSP microcontroller (JT8051) running a
// small test program instead of the DSP firmware: it answers the reset with
// AAh, asks for one DMA byte, plays it on the DAC and raises its interrupt
// (IRQ 7 by default). The card requests DMA on channel 1 only: DRQ 0, 2
// and 3 are never driven, and a channel 3 cycle passes on to the bus while
// the card has a request pending.
// With PC1512_MPU401, the MPU-401 at 330h: off (no decode, no UART, no
// IRQ), UART mode (3Fh acknowledged with FEh and IRQ 3), a data byte on
// MIDI OUT at 31,250 baud, and no byte sent outside UART mode.
// The image (sound_image.hex, made by tools/test_mister_sound.py) carries
// four bytes that give it the CRC-32 of the DSP 2.02 image; it is not the
// DSP firmware. Functional simulation only.
`timescale 1ns/1ps
module pc1512_mister_sound_tb;
 reg clk=0;
 always #10.416 clk=~clk;
 reg power_reset=1,reset=1;
 reg [1:0] sound_mode=0,sb_irq_select=0;reg sb_base_240=0,image_201=0,mpu_enabled=0;
 reg load_hold=0,load_start=0,load_write=0,load_finish=0;reg [12:0] load_addr=0;reg [7:0] load_data=0;
 wire image_valid,load_error;
 reg io_valid=0,io_write=0,io_rsp_ready=1;reg [15:0] io_address=0;reg [7:0] io_wdata=0;
 wire io_ready,io_rsp_valid,io_error;wire [7:0] io_rdata;
 wire pass_valid,pass_write,pass_rsp_ready;wire [15:0] pass_address;wire [7:0] pass_wdata;
 reg pass_reply=0;
 reg dma_valid=0,dma_write=0;reg [1:0] dma_channel=0;reg [7:0] dma_wdata=0;
 wire dma_ready,dma_rsp_valid,dma_error;wire [7:0] dma_rdata;
 wire pass_dma_valid,pass_dma_rsp_ready;
 wire [7:0] sound_irq;wire [3:0] sound_drq;
 wire midi_tx,midi_active;
 wire signed [15:0] audio_pcm;
 /* verilator lint_off UNUSEDSIGNAL */
 wire audio_dac,hd_seek_event,hd_irq5,hd_drq3,hd_fault,pass_write_unused,media_valid,media_write,media_rsp_ready;
 wire [31:0] media_lba;wire [8:0] media_offset;wire [7:0] media_wdata;
 /* verilator lint_on UNUSEDSIGNAL */
 // Channel 3 belongs to the hard disk controller: never requested here.
 always @(posedge clk)assert(sound_drq[3:2]==0 && !sound_drq[0])else $fatal(1,"DRQ outside channel 1: %b",sound_drq);
 always @(posedge clk)begin
  if(pass_reply && pass_rsp_ready)pass_reply<=0;
  if(pass_valid)pass_reply<=1;
 end
 pc1512_xt_devices dut(.clk(clk),.reset(reset),.hd_enabled(1'b0),.hd_present(1'b0),.hd_protected(1'b0),.hd_sectors(32'd0),.hd_type(2'd0),
  .disk_fast(1'b0),.fm_enabled(sound_mode!=0),.speaker_enabled(1'b0),.speaker(1'b0),
  .audio_dac(audio_dac),.audio_pcm(audio_pcm),
  .power_reset(power_reset),.sound_mode(sound_mode),.sb_base_240(sb_base_240),.sb_irq_select(sb_irq_select),
  .dsp_image_201(image_201),.mpu_enabled(mpu_enabled),.dsp_load_hold(load_hold),.dsp_load_start(load_start),.dsp_load_write(load_write),
  .dsp_load_finish(load_finish),.dsp_load_addr(load_addr),.dsp_load_data(load_data),.dsp_image_valid(image_valid),.dsp_load_error(load_error),
  .sound_irq(sound_irq),.sound_drq(sound_drq),.midi_tx(midi_tx),.midi_active(midi_active),.midi_rx(1'b1),
  .drive_sample(11'sd0),.hd_seek_event(hd_seek_event),
  .io_valid(io_valid),.io_ready(io_ready),.io_write(io_write),.io_address(io_address),.io_wdata(io_wdata),
  .io_rsp_valid(io_rsp_valid),.io_rsp_ready(io_rsp_ready),.io_rdata(io_rdata),.io_error(io_error),
  .pass_valid(pass_valid),.pass_ready(!pass_reply),.pass_write(pass_write),.pass_address(pass_address),.pass_wdata(pass_wdata),
  .pass_rsp_valid(pass_reply),.pass_rsp_ready(pass_rsp_ready),.pass_rdata(8'hee),.pass_error(1'b1),
  .dma_valid(dma_valid),.dma_ready(dma_ready),.dma_write(dma_write),.dma_channel(dma_channel),.dma_wdata(dma_wdata),
  .dma_rsp_valid(dma_rsp_valid),.dma_rsp_ready(1'b1),.dma_rdata(dma_rdata),.dma_error(dma_error),.dma_tc(1'b0),.dma_eop_n(1'b1),
  .pass_dma_valid(pass_dma_valid),.pass_dma_ready(1'b1),.pass_dma_rsp_ready(pass_dma_rsp_ready),.pass_dma_rsp_valid(1'b0),
  .pass_dma_rdata(8'hff),.pass_dma_error(1'b1),
  .hd_irq5(hd_irq5),.hd_drq3(hd_drq3),.hd_fault(hd_fault),
  .media_valid(media_valid),.media_ready(1'b0),.media_write(media_write),.media_lba(media_lba),.media_offset(media_offset),
  .media_wdata(media_wdata),.media_rsp_valid(1'b0),.media_rsp_ready(media_rsp_ready),.media_rdata(8'h00),.media_error(3'd0));
 reg [7:0] image[4096];
 task automatic cycles(input int count);
  repeat(count)@(negedge clk);
 endtask
 // One I/O cycle; returns the byte read and whether the card side answered.
 task automatic io(input logic wr,input logic [15:0] port,input logic [7:0] data,output logic [7:0] value,output logic passed);
  io_address=port;io_write=wr;io_wdata=data;io_valid=1;#1;
  while(!io_ready)begin cycles(1);#1;end
  passed=pass_valid;cycles(1);io_valid=0;
  while(!io_rsp_valid)cycles(1);
  value=io_rdata;cycles(1);
 endtask
 task automatic load(input int bytes);
  load_hold=1;cycles(4);load_start=1;cycles(1);load_start=0;
  for(int i=0;i<bytes;i++)begin load_addr=13'(i);load_data=image[i];load_write=1;cycles(1);load_write=0;cycles(1);end
  load_finish=1;cycles(1);load_finish=0;cycles(1);load_hold=0;cycles(2);
 endtask
 logic [7:0] v;logic p;
 int checks=0;
 initial begin
  $readmemh("sound_image.hex",image);
  cycles(4);power_reset=0;cycles(4);reset=0;cycles(4);
  // No card: 388h is the OPL2's port, reading FFh while it is off; 228h passes.
  io(0,16'h0388,0,v,p);assert(!p && v==8'hff)else $fatal(1,"no card 388h");
  io(0,16'h0228,0,v,p);assert(p && v==8'hee)else $fatal(1,"no card 228h");
  io(0,16'h022e,0,v,p);assert(p)else $fatal(1,"no card 22Eh");
  checks+=3;
  // AdLib: only 388h-389h.
  sound_mode=1;cycles(40);
  io(0,16'h0388,0,v,p);assert(!p && v!=8'hff)else $fatal(1,"AdLib status %h",v);
  io(0,16'h0228,0,v,p);assert(p)else $fatal(1,"AdLib mode decodes 228h");
  io(0,16'h022c,0,v,p);assert(p)else $fatal(1,"AdLib mode decodes the DSP");
  checks+=3;
  // Sound Blaster without an image: the DSP stays in reset.
  sound_mode=2;cycles(4);
  io(0,16'h0228,0,v,p);assert(!p && v!=8'hff)else $fatal(1,"SB FM status at 228h");
  io(0,16'h0229,0,v,p);assert(!p)else $fatal(1,"SB FM 229h");
  io(0,16'h0220,0,v,p);assert(p)else $fatal(1,"C/MS port decoded");
  io(0,16'h022c,0,v,p);assert(!p && v[7])else $fatal(1,"DSP write status in reset %h",v);
  io(0,16'h022e,0,v,p);assert(!p && !v[7])else $fatal(1,"DSP read status in reset %h",v);
  io(0,16'h062e,0,v,p);assert(!p)else $fatal(1,"ten-line alias of 22Eh");
  io(0,16'h0330,0,v,p);assert(p && !midi_active)else $fatal(1,"MPU-401 decoded while off");
  io(1,16'h0331,8'h3f,v,p);assert(p && sound_irq==0 && midi_tx)else $fatal(1,"MPU-401 answered while off");
  checks+=8;
  // A short image is refused; the full image is kept.
  load(4095);assert(load_error && !image_valid)else $fatal(1,"short image accepted");
  image_201=1;load(4096);assert(load_error && !image_valid)else $fatal(1,"image with the 2.01 CRC accepted");
  image_201=0;load(4096);assert(!load_error && image_valid)else $fatal(1,"2.02 CRC image refused");
  checks+=3;
  // DSP reset: 1 then 0 to 226h, then AAh in the read data port.
  io(1,16'h0226,1,v,p);cycles(10);io(1,16'h0226,0,v,p);
  begin
   int n=0;
   do begin io(0,16'h022e,0,v,p);n++;end while(!v[7] && n<2000);
   assert(v[7])else $fatal(1,"DSP never answered the reset");
  end
  io(0,16'h022a,0,v,p);assert(!p && v==8'haa)else $fatal(1,"DSP reset answer %h",v);
  checks+=2;
  // One DMA byte on channel 1, played on the DAC, then IRQ 7.
  begin
   int n=0;
   while(!sound_drq[1] && n<20000)begin cycles(1);n++;end
  end
  assert(sound_drq==4'b0010)else $fatal(1,"DRQ1 %b",sound_drq);
  // Negative control: a channel 3 cycle is not the card's; it passes on.
  dma_channel=3;dma_write=1;dma_wdata=8'ha5;dma_valid=1;#1;
  while(!dma_ready)begin cycles(1);#1;end
  assert(pass_dma_valid && !dut.sb_dma && sound_drq==4'b0010)else $fatal(1,"channel 3 cycle taken by the card");
  cycles(1);dma_valid=0;cycles(2);
  dma_channel=1;dma_write=1;dma_wdata=8'h5a;dma_valid=1;#1;
  while(!dma_ready)begin cycles(1);#1;end
  assert(!pass_dma_valid)else $fatal(1,"SB DMA passed on");
  cycles(1);dma_valid=0;
  while(!dma_rsp_valid)cycles(1);
  assert(!dma_error)else $fatal(1,"SB DMA error");
  cycles(2);assert(sound_drq==0)else $fatal(1,"DRQ1 stays after the transfer");
  begin
   int n=0;
   while(sound_irq==0 && n<20000)begin cycles(1);n++;end
  end
  assert(sound_irq==8'h80)else $fatal(1,"IRQ7 %b",sound_irq);
  // The DAC (5Ah: -38 x 256) at half scale, added to the FM at half scale.
  assert(dut.sb_sample==-16'sd9728)else $fatal(1,"DAC %0d",dut.sb_sample);
  #1 assert(audio_pcm==(dut.fm_sample>>>1)-16'sd4864)else $fatal(1,"mix %0d with FM %0d",audio_pcm,dut.fm_sample);
  io(0,16'h022e,0,v,p);cycles(4);
  assert(sound_irq==0)else $fatal(1,"IRQ not acknowledged by 22Eh");
  checks+=7;
  // IRQ line choice (7, 5, 3; code 3 is 7) and base 240h.
  sb_irq_select=1;cycles(1);assert(dut.sb_irq_line==8'h20)else $fatal(1,"IRQ choice 1");
  sb_irq_select=3;cycles(1);assert(dut.sb_irq_line==8'h80)else $fatal(1,"IRQ choice 3");
  sb_irq_select=2;cycles(1);assert(dut.sb_irq_line==8'h08)else $fatal(1,"IRQ choice 2");
  checks+=3;
  sb_base_240=1;cycles(2);
  io(0,16'h0248,0,v,p);assert(!p)else $fatal(1,"FM at 248h");
  io(0,16'h022e,0,v,p);assert(p)else $fatal(1,"22Eh decoded at base 240h");
  io(0,16'h024c,0,v,p);assert(!p)else $fatal(1,"DSP at 24Ch");
  checks+=3;
`ifdef PC1512_MPU401
  // MPU-401 at 330h, IRQ 3.
  sb_irq_select=0;mpu_enabled=1;cycles(4);
  assert(midi_active && midi_tx)else $fatal(1,"MPU-401 not active");
  io(0,16'h0331,0,v,p);assert(!p && v==8'hbf)else $fatal(1,"MPU-401 idle status %h",v);
  // Outside UART mode a data byte is not sent (negative control).
  io(1,16'h0330,8'h55,v,p);
  repeat(1536*12)begin cycles(1);assert(midi_tx)else $fatal(1,"MIDI OUT outside UART mode");end
  io(1,16'h0331,8'h3f,v,p);cycles(2);
  assert(sound_irq==8'h08)else $fatal(1,"IRQ3 after 3Fh: %b",sound_irq);
  io(0,16'h0331,0,v,p);assert(!v[7])else $fatal(1,"MPU-401 DSR* after 3Fh %h",v);
  io(0,16'h0330,0,v,p);assert(v==8'hfe)else $fatal(1,"MPU-401 acknowledge %h",v);
  cycles(2);assert(sound_irq==0)else $fatal(1,"IRQ3 stays after DATAPORT read");
  // A byte to DATAPORT: start bit, 8 data bits LSB first, stop bit, 1536
  // clocks (31,250 baud at 48 MHz) each, sampled in the middle.
  io(1,16'h0330,8'h93,v,p);
  begin
   int n=0;logic [9:0] frame;
   while(midi_tx && n<10000)begin cycles(1);n++;end
   assert(!midi_tx)else $fatal(1,"no start bit");
   cycles(768);
   for(int b=0;b<10;b++)begin frame[b]=midi_tx;if(b<9)cycles(1536);end
   assert(frame=={1'b1,8'h93,1'b0})else $fatal(1,"MIDI frame %b",frame);
   cycles(1536);assert(midi_tx)else $fatal(1,"line not idle after the stop bit");
  end
  // FFh leaves UART mode without an acknowledge.
  io(1,16'h0331,8'hff,v,p);cycles(2);
  assert(sound_irq==0)else $fatal(1,"acknowledge on leaving UART mode");
  mpu_enabled=0;cycles(2);
  assert(!midi_active)else $fatal(1,"MPU-401 stays active");
  checks+=11;
`endif
  // The image survives a machine reset.
  reset=1;cycles(4);reset=0;cycles(4);
  assert(image_valid)else $fatal(1,"image lost at machine reset");
  checks+=1;
  $display("{\"passed\":true,\"checks\":%0d}",checks);
  $finish;
 end
endmodule
