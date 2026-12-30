// SPDX-License-Identifier: GPL-3.0-or-later
// Host transport only. Guest storage, RTC and reset ports follow the SiDi manager.
wire loader_busy,rom_loader_busy,loader_error,disk_error,input_error;
wire rom_ioctl_wait;
reg previous_download,font_transaction,dsp_transaction;reg [15:0] font_index_latched;
wire font_index=ioctl_index==16'd4 || ioctl_index==16'd64;
wire route_font=previous_download ? font_transaction:font_index;
// The DSP image (pc1512_mister_dsp_loader) bypasses the ROM loader.
wire dsp_index,dsp_ioctl_wait;
wire route_dsp=previous_download ? dsp_transaction:dsp_index;
wire route_rom=!route_font && !route_dsp;
assign loader_busy=rom_loader_busy || font_busy || ioctl_download;
assign ioctl_wait=rom_ioctl_wait || dsp_ioctl_wait;
assign font_load_start=ioctl_download && !previous_download && font_index;
assign font_load_finish=!ioctl_download && previous_download && font_transaction;
assign font_load_abort=ioctl_download && previous_download && font_transaction && ioctl_index!=font_index_latched;
assign font_load_valid=ioctl_wr && route_font;assign font_load_wide=1;
assign font_load_address=ioctl_addr;assign font_load_data=ioctl_dout;
always @(posedge clk)begin
 if(reset)begin previous_download<=0;font_transaction<=0;dsp_transaction<=0;font_index_latched<=0;end
 else begin
  previous_download<=ioctl_download;
  if(ioctl_download && !previous_download)begin font_transaction<=font_index;dsp_transaction<=dsp_index;font_index_latched<=ioctl_index;end
 end
end
pc1512_mister_dsp_loader dsp_loader(.clk(clk),.reset(reset),.ioctl_download(ioctl_download && route_dsp),
 .ioctl_wr(ioctl_wr && route_dsp),.ioctl_index(ioctl_index),.ioctl_addr(ioctl_addr),.ioctl_dout(ioctl_dout),
 .selected(dsp_index),.ioctl_wait(dsp_ioctl_wait),.hold(dsp_load_hold),.load_start(dsp_load_start),
 .load_write(dsp_load_write),.load_finish(dsp_load_finish),.load_addr(dsp_load_addr),.load_data(dsp_load_data));
wire rom_ready,option_ready;
/* verilator lint_off UNUSEDSIGNAL */ wire [15:0] rom_progress; /* verilator lint_on UNUSEDSIGNAL */
pc1512_mister_loader loader(.clk(clk),.reset(reset),.initialized(initialized),
 .ioctl_download(ioctl_download && route_rom),.ioctl_wr(ioctl_wr && route_rom),.ioctl_wait(rom_ioctl_wait),
 .ioctl_index(ioctl_index),.ioctl_addr(ioctl_addr),.ioctl_dout(ioctl_dout),
 .rom_ready(rom_ready),.hd_rom_ready(option_ready),.error(loader_error),.busy(rom_loader_busy),
 .load_valid(load_valid),.load_write(load_write),.load_ready(load_ready),.load_address(load_address),
 .load_wdata(load_wdata),.load_be(load_be),.load_rsp_valid(load_rsp_valid),
 .load_rsp_ready(load_rsp_ready),.load_rdata(load_rdata),.bytes_received(rom_progress),.rom_crc(bios_crc));
assign bios_bytes=rom_progress[14:0];
always @* begin
 bios_ready=rom_ready;hd_rom_ready=option_ready;
 management_error=loader_error || disk_error || input_error || font_error;
 osd_enabled=0;scandoubler_disable=1;csync_disable=0;
 // Sound card, menu order AdLib, None, Sound Blaster (3 is taken as Sound
 // Blaster); a setting saved without this option reads 0, AdLib. sound_mode
 // is 0 none, 1 AdLib, 2 Sound Blaster. The FM chip answers in AdLib and
 // Sound Blaster. Bit 8, the SiDi's AdLib, is not used here.
 sound_mode=host_status[33:32]==0 ? 2'd1:host_status[33:32]==1 ? 2'd0:2'd2;
 sb_base_240=host_status[34];sb_irq_select=host_status[36:35]==3 ? 2'd0:host_status[36:35];
 mpu_enabled=host_status[38];dsp_image_201=host_status[39];
 audio_fm_enable=sound_mode!=0;audio_speaker_enable=!host_status[10];
 monitor_mono=host_status[20];drive_sounds_enabled=host_status[15];video_fast=host_status[23];
 // Menu order Normal,High,Low,Off; the player takes Normal,Low,High,Off.
 floppy_volume={host_status[16],host_status[17]};hd_volume={host_status[18],host_status[19]};
end
assign osd_write=0;assign osd_address=0;assign osd_data=0;
assign arm_read=|sd_rd;assign arm_write=|sd_wr;assign arm_lba=sd_lba;
assign arm_unit=(sd_rd[2] || sd_wr[2]) ? 2'd2 : (sd_rd[1] || sd_wr[1]) ? 2'd1 : 2'd0;
wire [3:0] disks_mounted;
always @* mounted_units=disks_mounted;
pc1512_mister_disk disk(.machine_reset(machine_reset),.clk(clk),.reset(reset),.flush(warm_reset),.allow_writes({host_status[22],host_status[21],host_status[1]}),
 .img_mounted(img_mounted),.img_readonly(img_readonly),.img_size(img_size),.mounted_units(disks_mounted),
 .media_present(media_present),.write_protected(write_protected),.error(disk_error),
 .unit_write_protected(unit_write_protected),.floppy_a_8spt(floppy_a_8spt),.floppy_a_single_sided(floppy_a_single_sided),.floppy_b_image_40(floppy_b_image_40),
 .hd_media_sectors(hd_media_sectors),.hd_drive_type(hd_drive_type),.settings_load(settings_load),
 .sd_rd(sd_rd),.sd_wr(sd_wr),.sd_ack(sd_ack),.sd_lba(sd_lba),.sd_buff_addr(sd_buff_addr),
 .sd_buff_dout(sd_buff_dout),.sd_buff_wr(sd_buff_wr),.sd_buff_din(sd_buff_din),
 .media_valid(media_valid),.media_ready(media_ready),.media_write(media_write),.media_unit(media_unit),.media_lba(media_lba),
 .media_offset(media_offset),.media_wdata(media_wdata),.media_mark_deleted(media_mark_deleted),
 .media_rsp_valid(media_rsp_valid),.media_rsp_ready(media_rsp_ready),.media_rdata(media_rdata),
 .media_error(media_error),.media_deleted(media_deleted));
pc1512_mister_inputs inputs(.clk(clk),.reset(reset),.focus(host_focus),.ps2_key(ps2_key),.ps2_mouse(ps2_mouse),
 .joystick_0(joystick_0),.joystick_1(joystick_1),.event_valid(keyboard_event_valid),.event_ready(keyboard_event_ready),
 .event_code(keyboard_event_code),.event_pressed(keyboard_event_pressed),.joystick(keyboard_joystick),
 .mouse_buttons(keyboard_mouse_buttons),.x_step(mouse_x_step),.x_positive(mouse_x_positive),
 .y_step(mouse_y_step),.y_positive(mouse_y_positive),.error(input_error));

// Drive B, status bits 27:26 in menu order 720K, 360K, Off (3 is taken as
// Off). Bit 12 is reserved and not read.
wire drive_b_fitted=!host_status[27];
wire drive_b_40=host_status[27:26]==2'd1;
reg [6:0] seed_index;
reg b_applied,config_safe_seen,config_target;
reg [1:0] config_state;
reg [7:0] drive_config_next,config_checksum_next;
wire config_pending=b_applied!=floppy_b_selected || config_state!=0;
assign rtc_seed_preserve_calendar=seed_index[6];
assign rtc_seed_valid=(!seed_index[6] || config_state!=0) && !reset;
assign rtc_seed_address=!seed_index[6] ? seed_index[5:0]:config_state==1 ? 6'd35:6'd63;
assign rtc_seed_data=!seed_index[6] ? seed(seed_index[5:0]):config_state==1 ? drive_config_next:config_checksum_next;
reg previous_reset,previous_load,previous_hd_mount;
always @(posedge clk) begin
 if(reset)begin
  run_enable<=0;warm_reset<=0;previous_reset<=0;previous_load<=0;previous_hd_mount<=0;
  seed_index<=0;b_applied<=1;config_safe_seen<=0;config_target<=1;config_state<=0;
  drive_config_next<=0;config_checksum_next<=0;
  hd_selected<=0;memory_640_selected<=0;ems_selected<=0;ndp_selected<=0;floppy_b_selected<=1;floppy_b_40_selected<=0;
  disk_fast<=0;bios_language_links<=7;font_configuration<=3;
 end else begin
  previous_reset<=host_reset;previous_load<=loader_busy;previous_hd_mount<=img_mounted[2];
  warm_reset<=(host_reset && !previous_reset) || (loader_busy && !previous_load) ||
   (img_mounted[2] && !previous_hd_mount) || settings_load || hd_selected!=host_status[7] ||
   memory_640_selected!=host_status[11] || ems_selected!=host_status[14] || ndp_selected!=host_status[28] ||
   floppy_b_selected!=drive_b_fitted || floppy_b_40_selected!=drive_b_40 || disk_fast!=host_status[13] ||
   bios_language_links!=~host_status[6:4];
  hd_selected<=host_status[7];memory_640_selected<=host_status[11];ems_selected<=host_status[14];ndp_selected<=host_status[28];
  floppy_b_selected<=drive_b_fitted;floppy_b_40_selected<=drive_b_40;disk_fast<=host_status[13];
  bios_language_links<=~host_status[6:4];font_configuration<=~host_status[3:2];
  run_enable<=rom_ready && font_ready && !font_error && !loader_busy && !host_reset && seed_index[6] && !config_pending;
  if(configuration_safe)config_safe_seen<=1;
  if(!seed_index[6] && rtc_seed_valid && rtc_seed_ready)seed_index<=seed_index+1'b1;
  // A settings file brings its own drive count, which is compared with the
  // menu once the file has been read.
  if(settings_busy && config_state==0)b_applied<=rtc_drive_config[6];
  if(seed_index[6] && config_state==0 && config_safe_seen && !settings_busy)begin
   if(b_applied!=floppy_b_selected)begin
    config_target<=floppy_b_selected;
    drive_config_next<={rtc_drive_config[7],floppy_b_selected,rtc_drive_config[5:0]};
    config_checksum_next<=rtc_config_checksum+rtc_drive_config-{rtc_drive_config[7],floppy_b_selected,rtc_drive_config[5:0]};
    config_state<=1;
   end else config_safe_seen<=0;
  end
  if(seed_index[6] && rtc_seed_valid && rtc_seed_ready)begin
   if(config_state==1)config_state<=2;
   else begin config_state<=0;b_applied<=config_target;end
  end
 end
end
