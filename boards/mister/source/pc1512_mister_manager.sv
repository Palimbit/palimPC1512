// SPDX-License-Identifier: GPL-3.0-or-later
// MiSTer hps_io management. BIOS=16KiB; A=360KiB; 512KiB guest RAM.
// No copyrighted firmware or disk bytes are embedded in this module.
module pc1512_mister_manager(
 input wire clk,reset,initialized,
 // For the hard disk: the PC restarts.
 input wire machine_reset,
 `include "pc1512_mister_host.vh"
 input wire font_ready,font_busy,font_error,
 output wire font_load_start,font_load_finish,font_load_abort,font_load_valid,font_load_wide,
 output wire [26:0] font_load_address,output wire [15:0] font_load_data,
 output reg run_enable,output reg warm_reset,output reg bios_ready,output reg hd_rom_ready,
 output reg hd_selected,audio_fm_enable,audio_speaker_enable,memory_640_selected,
 output reg monitor_mono,drive_sounds_enabled,output reg [1:0] floppy_volume,hd_volume,
 // Drive B (status bits 27:26): floppy_b_selected, a drive is fitted;
 // floppy_b_40_selected, it is the 360K drive.
 output reg ems_selected,ndp_selected,floppy_b_selected,floppy_b_40_selected,disk_fast,video_fast,input wire configuration_safe,
 // Sound cards (status bits 39:32) and the Sound Blaster DSP image load.
 output reg [1:0] sound_mode,sb_irq_select,output reg sb_base_240,dsp_image_201,mpu_enabled,
 output wire dsp_load_hold,dsp_load_start,dsp_load_write,dsp_load_finish,
 output wire [12:0] dsp_load_addr,output wire [7:0] dsp_load_data,
 input wire [7:0] rtc_drive_config,rtc_config_checksum,output wire rtc_seed_preserve_calendar,
 output wire media_present,output wire write_protected,output reg management_error,
 // Settings file of the clock chip, image slot 3 (512 bytes): load, a valid one
 // was mounted and the PC restarts; busy, the core is reading it.
 output wire settings_load,input wire settings_busy,
 output reg [3:0] mounted_units,output wire [3:0] unit_write_protected,output wire floppy_a_8spt,floppy_a_single_sided,floppy_b_image_40,
 output wire [31:0] hd_media_sectors,output wire [1:0] hd_drive_type,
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
 output wire keyboard_event_valid,input wire keyboard_event_ready,output wire [6:0] keyboard_event_code,output wire keyboard_event_pressed,
 output wire [5:0] keyboard_joystick,output wire [1:0] keyboard_mouse_buttons,
 output wire mouse_x_step,mouse_x_positive,mouse_y_step,mouse_y_positive,
 output reg [1:0] font_configuration,output reg [2:0] bios_language_links,
 output reg scandoubler_disable,csync_disable
);
 function automatic [7:0] seed(input [5:0] a);
  case(a)
   6,7,8:seed=1;10:seed=8'h26;11:seed=2;13:seed=8'h80;
   20:seed=8'h5f;21:seed=8'h0d;22:seed=8'h1c;23:seed=7;24:seed=8'h22;
   25,26,27,28,29,30,31,32:seed=8'hff;
   33,34:seed=10;35:seed=8'h60;36:seed=7;38,39:seed=8'he3;63:seed=8'hc0;
   default:seed=0;
  endcase
 endfunction
 `include "pc1512_mister_manager_body.vh"
endmodule
