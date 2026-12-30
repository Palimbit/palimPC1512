// SPDX-License-Identifier: GPL-3.0-or-later
`timescale 1ns/1ps
// Decoded hps_io signals, synthetic ROMs and sectors. No proprietary assets.
module pc1512_mister_host_tb;
 reg clk=0;
 always #5 clk=~clk;
 reg reset=1,initialized=0,host_reset=0,host_focus=0;
 reg [127:0] host_status=0;
 reg ioctl_download=0,ioctl_wr=0;
 reg [15:0] ioctl_index=0,ioctl_dout=0;
 reg [26:0] ioctl_addr=0;
 wire ioctl_wait;
 reg [3:0] img_mounted=0,sd_ack=0;
 reg img_readonly=0;
 reg [63:0] img_size=0;
 wire [3:0] sd_rd,sd_wr;
 wire [31:0] sd_lba;
 reg [12:0] sd_buff_addr=0;
 reg [15:0] sd_buff_dout=0;
 reg sd_buff_wr=0;
 wire [15:0] sd_buff_din;
 wire font_ready,font_busy,font_error;
 wire font_load_start,font_load_finish,font_load_abort,font_load_valid,font_load_wide;
 wire [26:0] font_load_address;wire [15:0] font_load_data;
 reg [12:0] font_probe_address=0;wire [7:0] font_probe_bits;
 wire run_enable,bios_ready,hd_rom_ready,management_error;
 wire memory_640_selected,ems_selected,floppy_b_selected,floppy_b_40_selected,monitor_mono;
 wire hd_selected,audio_fm_enable,audio_speaker_enable,drive_sounds_enabled,disk_fast,video_fast;
 wire [1:0] font_configuration,floppy_volume,hd_volume;
 wire [2:0] bios_language_links;
 wire [3:0] mounted_units,unit_write_protected;
 wire floppy_a_8spt,floppy_a_single_sided,floppy_b_image_40;
 wire [31:0] hd_media_sectors;
 wire [1:0] hd_drive_type;
 wire load_valid,load_write,load_rsp_ready;
 wire [17:0] load_address;
 wire [31:0] load_wdata;
 wire [3:0] load_be;
 reg load_rsp_valid=0;
 reg [31:0] load_rdata=0;
 reg [31:0] bios_ram[4096],option_ram[1024];
 integer writes=0,reads=0;
 reg inject_read_error=0;
 wire rtc_seed_valid;
 wire [5:0] rtc_seed_address;
 wire [7:0] rtc_seed_data;
 wire rtc_seed_ready=!run_enable;
 reg [7:0] nvram[64];
 reg media_valid=0,media_write=0,media_rsp_ready=0;
 reg [1:0] media_unit=0;
 reg [31:0] media_lba=0;
 reg [8:0] media_offset=0;
 reg [7:0] media_wdata=0;
 wire media_ready,media_rsp_valid;
 wire [7:0] media_rdata;
 wire [2:0] media_error;
 wire [1:0] sound_mode,sb_irq_select;wire sb_base_240,dsp_image_201,mpu_enabled;
 wire dsp_load_hold,dsp_load_start,dsp_load_write,dsp_load_finish;wire [12:0] dsp_load_addr;wire [7:0] dsp_load_data;
 integer dsp_starts=0,dsp_finishes=0,dsp_bytes=0,dsp_order_errors=0;
 always @(posedge clk)begin
  if(dsp_load_start)begin dsp_starts<=dsp_starts+1;dsp_bytes<=0;end
  if(dsp_load_finish)begin dsp_finishes<=dsp_finishes+1;assert(dsp_load_hold)else $fatal(1,"DSP finish outside the hold");end
  if(dsp_load_write)begin
   dsp_bytes<=dsp_bytes+1;
   if(!dsp_load_hold || dsp_load_addr!=13'(dsp_bytes) || dsp_load_data!=8'(dsp_bytes*7))dsp_order_errors<=dsp_order_errors+1;
  end
 end
 defparam dut.disk.EMPTY_CLOCKS=2;
 pc1512_mister_manager dut(.machine_reset(1'b0),
  .font_ready(font_ready),.font_busy(font_busy),.font_error(font_error),
  .font_load_start(font_load_start),.font_load_finish(font_load_finish),.font_load_abort(font_load_abort),
  .font_load_valid(font_load_valid),.font_load_wide(font_load_wide),.font_load_address(font_load_address),.font_load_data(font_load_data),
  .clk(clk),.reset(reset),.initialized(initialized),.host_status(host_status),.host_reset(host_reset),.host_focus(host_focus),
  .ioctl_download(ioctl_download),.ioctl_wr(ioctl_wr),.ioctl_index(ioctl_index),.ioctl_dout(ioctl_dout),.ioctl_addr(ioctl_addr),.ioctl_wait(ioctl_wait),
  .img_mounted(img_mounted),.img_readonly(img_readonly),.img_size(img_size),.sd_ack(sd_ack),.sd_rd(sd_rd),.sd_wr(sd_wr),.sd_lba(sd_lba),
  .sd_buff_addr(sd_buff_addr),.sd_buff_dout(sd_buff_dout),.sd_buff_wr(sd_buff_wr),.sd_buff_din(sd_buff_din),
  .ps2_key(11'b0),.ps2_mouse(25'b0),.joystick_0(32'b0),.joystick_1(32'b0),.keyboard_event_ready(1'b1),
  .run_enable(run_enable),.bios_ready(bios_ready),.hd_rom_ready(hd_rom_ready),.management_error(management_error),
  .memory_640_selected(memory_640_selected),.ems_selected(ems_selected),.floppy_b_selected(floppy_b_selected),.floppy_b_40_selected(floppy_b_40_selected),.monitor_mono(monitor_mono),
  .hd_selected(hd_selected),.audio_fm_enable(audio_fm_enable),
  .audio_speaker_enable(audio_speaker_enable),.drive_sounds_enabled(drive_sounds_enabled),
  .disk_fast(disk_fast),.video_fast(video_fast),.font_configuration(font_configuration),
  .bios_language_links(bios_language_links),.floppy_volume(floppy_volume),.hd_volume(hd_volume),
  .configuration_safe(1'b1),.rtc_drive_config(nvram[35]),.rtc_config_checksum(nvram[63]),
  .rtc_seed_valid(rtc_seed_valid),.rtc_seed_address(rtc_seed_address),.rtc_seed_data(rtc_seed_data),.rtc_seed_ready(rtc_seed_ready),
  .settings_load(),.settings_busy(1'b0),.mounted_units(mounted_units),.unit_write_protected(unit_write_protected),.floppy_a_8spt(floppy_a_8spt),
  .floppy_a_single_sided(floppy_a_single_sided),.floppy_b_image_40(floppy_b_image_40),.hd_media_sectors(hd_media_sectors),.hd_drive_type(hd_drive_type),
  .load_valid(load_valid),.load_write(load_write),.load_ready(!load_rsp_valid),.load_address(load_address),
  .load_wdata(load_wdata),.load_be(load_be),.load_rsp_valid(load_rsp_valid),.load_rsp_ready(load_rsp_ready),.load_rdata(load_rdata),
  .media_valid(media_valid),.media_ready(media_ready),.media_write(media_write),.media_unit(media_unit),.media_lba(media_lba),
  .media_offset(media_offset),.media_wdata(media_wdata),.media_mark_deleted(1'b0),.media_rsp_valid(media_rsp_valid),
  .media_rsp_ready(media_rsp_ready),.media_rdata(media_rdata),.media_error(media_error),
  .sound_mode(sound_mode),.sb_irq_select(sb_irq_select),.sb_base_240(sb_base_240),
  .dsp_image_201(dsp_image_201),.mpu_enabled(mpu_enabled),.dsp_load_hold(dsp_load_hold),.dsp_load_start(dsp_load_start),
  .dsp_load_write(dsp_load_write),.dsp_load_finish(dsp_load_finish),.dsp_load_addr(dsp_load_addr),.dsp_load_data(dsp_load_data));

 always @(posedge clk) begin
  if(rtc_seed_valid && rtc_seed_ready)nvram[rtc_seed_address]<=rtc_seed_data;
  if(load_rsp_ready)load_rsp_valid<=0;
  if(load_valid && !load_rsp_valid)begin
   assert(!run_enable && load_be==4'hf)else $fatal(1,"loader shares bus with CPU");
   load_rsp_valid<=1;
   if(load_write)writes<=writes+1;else reads<=reads+1;
   if(load_address>=18'h3f000)begin
    if(load_write)bios_ram[load_address[11:0]]<=load_wdata;
    else load_rdata<=bios_ram[load_address[11:0]] ^ {31'b0,inject_read_error};
   end else begin
    assert(load_address>=18'h32000 && load_address<18'h32400)else $fatal(1,"bad option address");
    if(load_write)option_ram[load_address[9:0]]<=load_wdata;
    else load_rdata<=option_ram[load_address[9:0]];
   end
  end
 end
 pc1512_font_rom font(.clk(clk),.reset(reset),.fetch(1'b1),.quadrant(font_probe_address[12:11]),.character(font_probe_address[10:3]),.row(font_probe_address[2:0]),.bits(font_probe_bits),
  .load_start(font_load_start),.load_finish(font_load_finish),.load_abort(font_load_abort),.load_valid(font_load_valid),
  .load_wide(font_load_wide),.load_address(font_load_address),.load_data(font_load_data),.ready(font_ready),.busy(font_busy),.error(font_error));
 task automatic cycles(input int count);
  repeat(count)@(negedge clk);
 endtask
 task automatic send_rom(input int slot,input int size);
  ioctl_index=16'(slot);ioctl_download=1;cycles(2);
  for(int offset=0;offset<size;offset+=2)begin
   while(ioctl_wait)cycles(1);
   ioctl_addr=27'(offset);ioctl_wr=1;
   if(slot==3)begin
    case(offset)
     0:ioctl_dout=16'haa55;
     2:ioctl_dout=16'hf908; // 55+AA+08+F9 = 0 modulo 256
     default:ioctl_dout=0;
    endcase
   end else if(slot==5 || slot==128)ioctl_dout={8'((offset+1)*7),8'(offset*7)};
   else ioctl_dout=16'(offset)^16'h5a3c;
   cycles(1);ioctl_wr=0;
   // hps_io spaces its words; the DSP loader takes the high byte in between.
   if(slot==5 || slot==128)cycles(1);
  end
  ioctl_download=0;cycles(2);
  while(ioctl_wait)cycles(1);
  while(font_busy)cycles(1);
  cycles(4);
 endtask
 task automatic mount(input logic [1:0] slot,input logic [63:0] size,input logic ro);
  img_mounted=4'b0001<<slot;img_size=size;img_readonly=ro;cycles(1);img_mounted=0;cycles(3);
 endtask
 task automatic request(input logic [1:0] slot,input logic [31:0] lba,input logic [8:0] offs,
                        input logic wr,input logic [7:0] data);
  while(!media_ready)cycles(1);
  media_unit=slot;media_lba=lba;media_offset=offs;media_write=wr;media_wdata=data;
  media_valid=1;cycles(1);media_valid=0;
 endtask
 task automatic response(input logic [7:0] value,input logic [2:0] error);
  while(!media_rsp_valid)cycles(1);
  cycles(3);
  assert(media_rsp_valid && media_error==error && media_rdata==value)else $fatal(1,"wrong or unstable media reply");
  media_rsp_ready=1;cycles(1);media_rsp_ready=0;
 endtask
 initial begin
  cycles(4);reset=0;cycles(2);
  assert(ioctl_wait && !run_enable)else $fatal(1,"CPU released before initialization");
  initialized=1;
  send_rom(0,16384);
  assert(bios_ready && !run_enable && !font_ready)else $fatal(1,"CPU started without a font");
  send_rom(64,8192); // Stock Main_MiSTer boot1.rom encoding, not index 1.
  assert(font_ready && bios_ready && run_enable)else $fatal(1,"auto font did not preserve BIOS");
  for(int a=0;a<8192;a++)begin
   font_probe_address=13'(a);cycles(1);#1;
   assert(font_probe_bits==8'(((a&~1)^16'h5a3c)>>(8*(a&1))))else $fatal(1,"wide font lane/bank/edge %0d",a);
  end
  send_rom(4,8190);
  assert(!font_ready && font_error && !run_enable && bios_ready)else $fatal(1,"short font or target isolation");
  send_rom(4,8192);
  assert(font_ready && !font_error && run_enable && bios_ready)else $fatal(1,"manual font recovery");
  ioctl_index=4;ioctl_download=1;cycles(2);
  ioctl_addr=0;ioctl_dout=16'h1289;ioctl_wr=1;cycles(1);ioctl_wr=0;
  ioctl_index=64;cycles(2);ioctl_download=0;cycles(4);
  assert(!font_ready && font_error && !run_enable && bios_ready)else $fatal(1,"changing font target during transfer accepted");
  send_rom(64,8192);
  assert(font_ready && !font_error && run_enable && bios_ready)else $fatal(1,"font recovery after changed target");
  assert(run_enable && bios_ready && !management_error && writes==4096 && reads==4096)else $fatal(1,"BIOS CRC/readback");
  assert(bios_ram[0]==32'h5a3e5a3c && bios_ram[4095]==32'h65c265c0)else $fatal(1,"BIOS word ordering");
  send_rom(3,4096);
  assert(run_enable && hd_rom_ready && bios_ready && !management_error && writes==5120 && reads==5120)else $fatal(1,"Xebec CRC/readback");
  assert(option_ram[0]==32'hf908aa55)else $fatal(1,"Xebec ordering");
  host_status[11]=1;host_status[27:26]=2;host_status[14]=1;host_status[20]=1;cycles(20);
  assert(run_enable && memory_640_selected && ems_selected && !floppy_b_selected && !floppy_b_40_selected && monitor_mono &&
         nvram[35]==8'h20 && nvram[63]==0)else $fatal(1,"menu/NVR update");
  // Replay the unchanged saved-option bit layout through the real manager.
  for(int profile=0;profile<64;profile++)begin
   host_status=128'((profile*32'h9e377)&28'hf9ffffe);cycles(40);
   assert(run_enable && memory_640_selected==host_status[11] && ems_selected==host_status[14] &&
          floppy_b_selected==!host_status[27] && floppy_b_40_selected==(host_status[27:26]==1) && hd_selected==host_status[7] &&
          monitor_mono==host_status[20] && audio_fm_enable==(host_status[33:32]!=1) &&
          audio_speaker_enable==!host_status[10] &&
          drive_sounds_enabled==host_status[15] && disk_fast==host_status[13] && video_fast==host_status[23] &&
          font_configuration==~host_status[3:2] && bios_language_links==~host_status[6:4] &&
          floppy_volume=={host_status[16],host_status[17]} && hd_volume=={host_status[18],host_status[19]} &&
          nvram[35][6]==!host_status[27])else $fatal(1,"saved configuration profile %0d",profile);
  end
  // Drive B, bits 27:26: 720K, 360K, Off (3 read as Off). Bit 12, once
  // Drive B On/Off, changes nothing. Every change of the drive restarts the
  // PC; the drive count in the NVR follows fitted or not.
  host_status=0;cycles(40);
  begin
   int previous;previous=0;
   for(int code=0;code<8;code++)begin
    bit restarted;int drive;
    drive=code[1:0]==3 ? 2:code[1:0];restarted=0;
    host_status[27:26]=2'(code);host_status[12]=code[2];
    repeat(40)begin cycles(1);if(dut.warm_reset)restarted=1;end
    assert(run_enable && floppy_b_selected==(drive!=2) && floppy_b_40_selected==(drive==1) &&
           nvram[35][6]==(drive!=2) && restarted==(drive!=previous))else $fatal(1,"Drive B code %0d",code);
    previous=drive;
   end
   // Bit 12 alone: no restart, drive B unchanged (Off from code 7).
   begin
    bit restarted;restarted=0;host_status[12]=0;
    repeat(40)begin cycles(1);if(dut.warm_reset)restarted=1;end
    assert(run_enable && !restarted && !floppy_b_selected)else $fatal(1,"bit 12 changed drive B");
   end
  end
  host_status=0;cycles(40);
  // Bits 25:24 (once Analog output) are reserved: no restart, no change.
  for(int code=0;code<4;code++)begin
   bit restarted;restarted=0;host_status[25:24]=2'(code);
   repeat(40)begin cycles(1);if(dut.warm_reset)restarted=1;end
   assert(run_enable && !restarted && floppy_b_selected && !floppy_b_40_selected)else $fatal(1,"reserved bits 25:24 = %0d",code);
  end
  host_status[25:24]=0;
  // Sound cards, MiSTer bits 39:32; bit 37 (once SB DMA) is reserved and
  // changes nothing.
  for(int code=0;code<256;code++)begin
   host_status[39:32]=8'(code);cycles(2);
   assert(sound_mode==(code[1:0]==0 ? 1:code[1:0]==1 ? 0:2) && audio_fm_enable==(code[1:0]!=1) &&
          sb_base_240==code[2] && sb_irq_select==(code[4:3]==3 ? 0:code[4:3]) &&
          mpu_enabled==code[6] && dsp_image_201==code[7] && run_enable)else $fatal(1,"sound settings %0d",code);
  end
  host_status[39:32]=0;
  // DSP image: menu entry 5 and boot2.rom (index 80h), 4096 bytes each, low
  // byte first, held for the store and never seen by the ROM loader.
  send_rom(5,4096);
  assert(dsp_starts==1 && dsp_finishes==1 && dsp_bytes==4096 && dsp_order_errors==0 && !dsp_load_hold &&
         bios_ready && run_enable && !management_error && writes==5120)else $fatal(1,"DSP image from the menu");
  send_rom(128,4096);
  assert(dsp_starts==2 && dsp_finishes==2 && dsp_bytes==4096 && dsp_order_errors==0 && !dsp_load_hold &&
         bios_ready && run_enable && !management_error && writes==5120)else $fatal(1,"DSP image from boot2.rom");
  host_status=128'h105800;cycles(40);
  mount(0,163840,0);
  assert(mounted_units==1 && floppy_a_8spt && floppy_a_single_sided)else $fatal(1,"160K image");
  mount(0,184320,0);
  assert(mounted_units==1 && !floppy_a_8spt && floppy_a_single_sided)else $fatal(1,"180K image");
  mount(0,327680,0);
  assert(mounted_units==1 && floppy_a_8spt && !floppy_a_single_sided)else $fatal(1,"320K image");
  // B takes a 360K (720 sectors) or a 720K (1440 sectors) image.
  mount(1,368640,0);
  assert(mounted_units[1] && floppy_b_image_40 && !management_error)else $fatal(1,"360K image in B");
  mount(1,163840,0);
  assert(!mounted_units[1] && management_error)else $fatal(1,"160K image accepted in B");
  mount(0,368640,0);mount(1,737280,1);mount(2,10653696,0);
  assert(mounted_units==7 && !floppy_b_image_40 && hd_media_sectors==20808 && hd_drive_type==0)else $fatal(1,"A/B/10M image");
  mount(2,21411840,0);
  assert(mounted_units==7 && hd_media_sectors==41820 && hd_drive_type==2)else $fatal(1,"20M image");
  host_status[1]=1;cycles(4);
  assert(unit_write_protected[2:0]==3'b110)else $fatal(1,"write protection of A only");
  host_status[22]=1;cycles(4);
  assert(unit_write_protected[2:0]==3'b010)else $fatal(1,"write protection of C");
  host_status[21]=1;cycles(4);
  assert(unit_write_protected[1])else $fatal(1,"readonly image exposed");
  request(1,0,0,1,8'hab);response(0,1);
  request(2,41819,9,0,0);
  wait(sd_rd==4);cycles(1);
  assert(sd_lba==41819)else $fatal(1,"HD LBA");
  sd_ack=4;
  for(int i=0;i<256;i++)begin
   sd_buff_addr=13'(i);sd_buff_dout={8'hd3,8'(i)};sd_buff_wr=1;cycles(1);
  end
  sd_buff_wr=0;sd_ack=0;response(8'hd3,0);
  request(2,41819,9,1,8'he7);response(0,0);
  request(2,41819,511,1,8'h19);
  wait(sd_wr==4);cycles(1);sd_buff_addr=0;sd_ack=4;cycles(1);
  for(int i=0;i<256;i++)begin
   sd_buff_addr=13'(i);cycles(1);
   assert(sd_buff_din=={i==4 ? 8'he7 : i==255 ? 8'h19 : 8'hd3,8'(i)})else $fatal(1,"sector writeback at %0d",i);
  end
  sd_buff_addr=256;cycles(1);sd_ack=0;response(0,0);
  request(2,41820,0,0,0);response(0,1);
  mount(0,1,0);
  assert(management_error && !mounted_units[0] && mounted_units[2:1]==3)else $fatal(1,"invalid image mount");
  mount(0,368640,0);
  assert(!management_error && mounted_units==7)else $fatal(1,"valid image recovery");
  inject_read_error=1;send_rom(0,16384);
  assert(!run_enable && !bios_ready && management_error)else $fatal(1,"corrupt BIOS readback accepted");
  reset=1;cycles(4);reset=0;inject_read_error=0;cycles(3);
  send_rom(64,8192);
  assert(font_ready && !bios_ready && !run_enable)else $fatal(1,"font alone released CPU");
  send_rom(0,16384);
  assert(font_ready && bios_ready && run_enable && !management_error)else $fatal(1,"font-first cold boot order failed");
  host_reset=1;cycles(4);
  assert(font_ready && bios_ready && !run_enable)else $fatal(1,"warm reset discarded external ROMs");
  host_reset=0;cycles(4);
  assert(font_ready && bios_ready && run_enable)else $fatal(1,"warm reset recovery failed");
  $display("PASS: runtime font CRC/banks/reset, ROS/Xebec CRC, RAM/menu/CMOS, sound settings, DSP image, A/B/HD geometry, HPS read/write, protected/ejected media and corrupt BIOS rejection");
  $finish;
 end
 initial begin #6000000;$fatal(1,"MiSTer host test timeout");end
endmodule
