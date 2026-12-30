// SPDX-License-Identifier: GPL-3.0-or-later
module sidi_manager_lab(
 input wire clk,reset,spi_sck,spi_mosi,spi_ss2_n,spi_ss3_n,spi_ss4_n,output wire spi_miso,
 output wire font_ready,font_busy,font_error,
 input wire [12:0] font_probe_address,output wire [7:0] font_probe_bits,
 output wire run_enable,output reg warm_reset,output reg bios_ready,output wire hd_rom_ready,
 output wire ems_selected,hd_selected,audio_fm_enable,audio_speaker_enable,memory_640_selected,floppy_b_selected,disk_fast,video_fast,drive_sounds_enabled,
 input wire configuration_safe,input wire [7:0] rtc_drive_config,rtc_config_checksum,output wire rtc_seed_preserve_calendar,
 output reg media_present,output wire write_protected,output reg management_error,
 output wire load_valid,load_write,input wire load_ready,output wire [17:0] load_address,
 output wire [31:0] load_wdata,output wire [3:0] load_be,
 input wire load_rsp_valid,output wire load_rsp_ready,input wire [31:0] load_rdata,
 output wire rtc_seed_valid,input wire rtc_seed_ready,output wire [5:0] rtc_seed_address,output wire [7:0] rtc_seed_data,
 input wire media_valid,output wire media_ready,input wire media_write,input wire [1:0] media_unit,input wire [31:0] media_lba,
 input wire [8:0] media_offset,input wire [7:0] media_wdata,input wire media_mark_deleted,
 output reg media_rsp_valid,input wire media_rsp_ready,output reg [7:0] media_rdata,output reg [2:0] media_error,
 output wire media_deleted,
 output reg osd_enabled,output wire osd_write,output wire [10:0] osd_address,output wire [7:0] osd_data,
 output wire [31:0] bios_crc,output wire [14:0] bios_bytes,
 output wire arm_read,arm_write,output wire [1:0] arm_unit,output wire [31:0] arm_lba,
 output wire [3:0] mounted_units,unit_write_protected,output wire floppy_a_8spt,floppy_b_image_40,floppy_b_40_selected,output wire [31:0] hd_media_sectors,output wire [1:0] hd_drive_type,
 output wire keyboard_event_valid,input wire keyboard_event_ready,output wire [6:0] keyboard_event_code,output wire keyboard_event_pressed,
 output wire [5:0] keyboard_joystick,output wire [1:0] keyboard_mouse_buttons,
 output wire mouse_x_step,mouse_x_positive,mouse_y_step,mouse_y_positive,
 input wire [9:0] hpos,input wire [8:0] vpos,input wire active,ce_in,hs_in,vs_in,cs_in,blank_in,
 input wire [5:0] r_in,g_in,b_in,output wire ce,hs,vs,cs,blank,output wire [5:0] red,green,blue,
 output wire mount_event,output wire [1:0] font_configuration,output wire [2:0] bios_language_links,
 output wire scandoubler_disable,csync_disable
);
 wire font_load_start,font_load_finish,font_load_abort,font_load_valid,font_load_wide;
 wire [26:0] font_load_address;wire [15:0] font_load_data;
 wire monitor_mono,floppy_a_single_sided;
 wire [1:0] floppy_volume,hd_volume;
 pc1512_font_rom font(.clk(clk),.reset(reset),.fetch(1'b1),.quadrant(font_probe_address[12:11]),.character(font_probe_address[10:3]),.row(font_probe_address[2:0]),.bits(font_probe_bits),
  .load_start(font_load_start),.load_finish(font_load_finish),.load_abort(font_load_abort),
  .load_valid(font_load_valid),.load_wide(font_load_wide),.load_address(font_load_address),.load_data(font_load_data),
  .ready(font_ready),.busy(font_busy),.error(font_error));
 pc1512_sidi_manager #(.EMPTY_CLOCKS(2)) manager(.machine_reset(1'b0),.sck(spi_sck),.mosi(spi_mosi),.ss_data_n(spi_ss2_n),.ss_osd_n(spi_ss3_n),.ss_user_n(spi_ss4_n),.miso(spi_miso),.*);
 pc1512_mist_osd osd(.enabled(osd_enabled),.write(osd_write),.address(osd_address),.data(osd_data),.*);
 wire time_valid;wire time_ready=1;wire [2:0] time_index;wire [7:0] time_data; // no clock chip here
 wire settings_load;wire settings_busy=0; // the settings file is tested by tools/test_settings.py
 assign mount_event=manager.mount_event;
endmodule
