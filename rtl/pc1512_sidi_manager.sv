// SPDX-License-Identifier: GPL-3.0-or-later
// SiDi/MiST management. BIOS=16KiB; A=360KiB; 512KiB guest RAM.
// No copyrighted firmware or disk bytes are embedded in this module.
// LOAD_VERIFY=1 reads each loaded ROM back from the SDRAM and compares a CRC
// before releasing the machine (board diagnosis). With 0 the ROM is accepted
// when its size is right, and a bad ROM fails as a bad chip would.
module pc1512_sidi_manager #(parameter integer EMPTY_CLOCKS=192000000,
`ifdef PC1512_LOAD_VERIFY
 parameter bit LOAD_VERIFY=1
`else
 parameter bit LOAD_VERIFY=0
`endif
)(
 // EMPTY_CLOCKS: how long a drive is empty while its disk is changed (4 s).
 // machine_reset: the PC restarts.
 input wire machine_reset,
 input wire clk,reset,sck,mosi,ss_data_n,ss_osd_n,ss_user_n,output wire miso,
 input wire font_ready,font_busy,font_error,
 output wire font_load_start,font_load_finish,font_load_abort,font_load_valid,font_load_wide,
 output wire [26:0] font_load_address,output wire [15:0] font_load_data,
 output reg run_enable,output reg warm_reset,output reg bios_ready,output reg hd_rom_ready,
 output reg hd_selected,audio_fm_enable,audio_speaker_enable,memory_640_selected,
 output reg monitor_mono,drive_sounds_enabled,output reg [1:0] floppy_volume,hd_volume,
 // Drive B (status bits 27:26): floppy_b_selected, a drive is fitted;
 // floppy_b_40_selected, it is the 360K drive.
 output reg ems_selected,floppy_b_selected,floppy_b_40_selected,disk_fast,video_fast,input wire configuration_safe,
 input wire [7:0] rtc_drive_config,rtc_config_checksum,output wire rtc_seed_preserve_calendar,
 output wire media_present,output wire write_protected,output reg management_error,
 // Settings file of the clock chip, image slot 3 (512 bytes): load, a valid one
 // was mounted and the PC restarts; busy, the core is reading it.
 output reg settings_load,input wire settings_busy,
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
 // Time of the board: the firmware sends it every second if a USB clock is
 // connected (command 22h, eight bytes).
 output wire time_valid,input wire time_ready,output wire [2:0] time_index,output wire [7:0] time_data,
 output reg osd_enabled,output wire osd_write,output wire [10:0] osd_address,output wire [7:0] osd_data,
 output wire [31:0] bios_crc,output wire [14:0] bios_bytes,
 output wire arm_read,arm_write,output wire [1:0] arm_unit,output wire [31:0] arm_lba,
 output wire keyboard_event_valid,input wire keyboard_event_ready,output wire [6:0] keyboard_event_code,output wire keyboard_event_pressed,
 output wire [5:0] keyboard_joystick,output wire [1:0] keyboard_mouse_buttons,
 output wire mouse_x_step,mouse_x_positive,mouse_y_step,mouse_y_positive,
 output reg [1:0] font_configuration,output reg [2:0] bios_language_links,
 output wire scandoubler_disable,output reg csync_disable
);
 // The line rate is the firmware's (scandoubler_disable in mist.ini).
 reg firmware_scandoubler_disable;
 assign scandoubler_disable=firmware_scandoubler_disable;
 wire rx_valid,rx_ready,rx_sof,frame_end,overflow;wire [7:0] rx_data;wire [1:0] rx_channel;
 wire [8:0] sector_address;wire sector_clock_enable;reg [7:0] sector_q;
 pc1512_mist_spi spi(.clk(clk),.reset(reset),.sck(sck),.mosi(mosi),.ss_data_n(ss_data_n),.ss_osd_n(ss_osd_n),.ss_user_n(ss_user_n),.miso(miso),
  .rx_valid(rx_valid),.rx_ready(rx_ready),.rx_data(rx_data),.rx_channel(rx_channel),.rx_sof(rx_sof),.frame_end(frame_end),.overflow(overflow),
  .sector_read(arm_read),.sector_write(arm_write),.sector_unit(arm_unit),.sector_lba(arm_lba),.sector_address(sector_address),.sector_data(sector_q),.sector_clock_enable(sector_clock_enable));
 reg [7:0] command;reg [1:0] channel;reg [11:0] count;
 wire take=rx_valid && rx_ready;wire payload=take && !rx_sof;
 wire user_byte=payload && channel==2;wire data_byte=payload && channel==0;
 wire mount_event=user_byte && command==8'h1c && count==0 && rx_data<4;
 wire bios_byte=data_byte && command==8'h54 && downloading && !download_font;
 wire font_byte=data_byte && command==8'h54 && downloading && download_font;
 reg [7:0] file_index;reg downloading,download_bad,download_hd,download_font;reg [7:0] option_sum;reg [31:0] bios_expected;reg [14:0] bios_byte_count;
 // One BIOS target: automatic slot0, generic manual slot1, and the dedicated
 // Load BIOS slot2 observed with the SiDi ARM firmware ATH231214.
 // Match the full byte: extension-index bits must not alias another file.
 wire bios_index=file_index==8'd0 || file_index==8'd1 || file_index==8'd2;
 // Dedicated F3 on newer menus; ordinal slot5 observed with the ATH231214
 // ARM firmware when selecting this menu's HD card ROM entry.
 // Match full indices; both retain the same size/header/sum/readback checks.
 wire option_index=file_index==8'd3 || file_index==8'd5;
 // F4 and the ordinal slot following the existing HD ROM entry. Full indices.
 wire font_index=file_index==8'd4 || file_index==8'd6;
 assign font_load_start=data_byte && command==8'h53 && count==0 && rx_data!=0 && font_index;
 assign font_load_finish=data_byte && command==8'h53 && count==0 && rx_data==0 && downloading && download_font;
 assign font_load_abort=overflow && (download_font || font_busy);
 assign font_load_valid=font_byte;assign font_load_wide=0;
 assign font_load_address={13'b0,font_bytes};assign font_load_data={8'b0,rx_data};
 reg [13:0] font_bytes;
 reg [14:0] byte_total;reg [1:0] pack_index;reg [31:0] packed_word;
 reg [31:0] crc,expected_crc;reg [11:0] word_index;
 reg [2:0] load_state;reg [1:0] verify_lane;reg [31:0] verify_word;
 localparam LIDLE=0,LWRITE=1,LWRITE_WAIT=2,LREAD=3,LREAD_WAIT=4,LCHECK=5;
 reg menu_reset;reg [2:0] protect_off;
 reg [6:0] seed_index;
 // Change only the drive-count bit and its checksum after the bus has drained.
 // The CPU remains held until both writes commit; all other NVR/RTC bytes survive.
 reg b_applied,config_safe_seen,config_target;
 reg [1:0] config_state;
 reg [7:0] drive_config_next,config_checksum_next;
 wire config_pending=b_applied!=floppy_b_selected || config_state!=0;
 assign rtc_seed_preserve_calendar=seed_index[6];
 assign rtc_seed_valid=(!seed_index[6] || config_state!=0) && !reset;
 assign rtc_seed_address=!seed_index[6] ? seed_index[5:0]:config_state==1 ? 6'd35:6'd63;
 // Cold battery image: colour 80 columns, two floppy drives, checksum of 20..63.
 function automatic [7:0] seed(input [5:0] a);
  case(a)
   6,7,8:seed=1;10:seed=8'h26;11:seed=2;13:seed=8'h80;
   20:seed=8'h5f;21:seed=8'h0d;22:seed=8'h1c;23:seed=7;24:seed=8'h22;
   25,26,27,28,29,30,31,32:seed=8'hff;
   33,34:seed=10;35:seed=8'h60;36:seed=7;38,39:seed=8'he3;63:seed=8'hc0;
   default:seed=0;
  endcase
 endfunction
 assign rtc_seed_data=!seed_index[6] ? seed(seed_index[5:0]):config_state==1 ? drive_config_next:config_checksum_next;
 reg [15:0] sectors_a,sectors_b,sectors_hd;
 assign media_present=mounted_units[0];
 assign unit_write_protected={1'b0,~protect_off} | ~mounted_units;
 assign write_protected=unit_write_protected[0];
 assign floppy_a_8spt=sectors_a==320 || sectors_a==640;
 assign floppy_a_single_sided=sectors_a==320 || sectors_a==360;
 // B takes a 720K image (80 cylinders) or a 360K one (40 cylinders).
 assign floppy_b_image_40=sectors_b==720;
 assign hd_media_sectors={16'b0,sectors_hd};
 assign hd_drive_type=sectors_hd==41820 ? 2'd2:2'd0;
 wire [15:0] requested_sectors=media_unit==0 ? sectors_a:media_unit==1 ? sectors_b:media_unit==2 ? sectors_hd:16'd1;
 assign bios_crc=~bios_expected;assign bios_bytes=(download_hd || download_font) ? bios_byte_count:byte_total;
 assign load_valid=(load_state==LWRITE || (LOAD_VERIFY && load_state==LREAD)) && !reset;
 assign load_write=load_state==LWRITE;assign load_address={download_hd ? 6'h32:6'h3f,word_index};
 assign load_wdata=packed_word;assign load_be=4'hf;
 assign load_rsp_ready=load_state==LWRITE_WAIT || (LOAD_VERIFY && load_state==LREAD_WAIT);
 function automatic [31:0] crc_byte(input [31:0] c,input [7:0] d);
  reg [31:0] v;begin v=c^{24'b0,d};for(integer i=0;i<8;i=i+1)v=v[0] ? (v>>1)^32'hedb88320:v>>1;crc_byte=v;end
 endfunction
 wire [31:0] next_crc=crc_byte(crc,load_state==LCHECK ? verify_word[7:0]:rx_data);
 // Stall BIOS bytes until their word is committed. During the longer readback
 // pass keep serving ARM status/OSD/input traffic instead of filling the FIFO.
 wire key_ready;
 // Font transfer/readback is independent of the SDRAM ROM verifier. Keep
 // accepting its SPI bytes even when BIOS verification is still running.
 wire loader_byte=!rx_sof && channel==0 &&
  ((command==8'h53 && (rx_data!=0 ? !font_index:!download_font)) ||
   (command==8'h54 && downloading && !download_font));
 assign time_valid=rx_valid && !rx_sof && channel==2 && command==8'h22;assign time_index=count[2:0];assign time_data=rx_data;
 assign rx_ready=((load_state==LIDLE || !loader_byte) && (rx_sof || channel!=2 || command!=8'h05 || key_ready)) && (!time_valid || time_ready);
 assign osd_write=payload && channel==1 && command[7:3]==5'b00100 && count<256;
 assign osd_address={command[2:0],count[7:0]};assign osd_data=rx_data;
 pc1512_mist_inputs inputs(.clk(clk),.reset(reset),.focus(osd_enabled),
  .key_valid(user_byte && command==8'h05),.key_data(rx_data),.key_ready(key_ready),
  .joy_valid(user_byte && (command==8'h02 || command==8'h03) && count==0),.joy_index(command[0]),.joy_data(rx_data),
  .mouse_valid(user_byte && command==8'h04 && count<3),.mouse_index(count[1:0]),.mouse_data(rx_data),
  .event_valid(keyboard_event_valid),.event_ready(keyboard_event_ready),.event_code(keyboard_event_code),.event_pressed(keyboard_event_pressed),
  .joystick(keyboard_joystick),.mouse_buttons(keyboard_mouse_buttons),.x_step(mouse_x_step),.x_positive(mouse_x_positive),.y_step(mouse_y_step),.y_positive(mouse_y_positive));

 // One 512-byte, dual-clock cache. Port A has one address for both read/write;
 // the SCK port is read-only. No 360KiB FPGA RAM and no second SDRAM controller.
 reg [7:0] cache[0:511];reg [7:0] cache_q;
 reg cache_valid,cache_dirty;reg [15:0] cache_lba;reg [1:0] cache_unit;
 reg pending,pending_write;reg [15:0] pending_lba;reg [1:0] pending_unit;reg [8:0] pending_offset;reg [7:0] pending_data;
 reg [2:0] media_state;
 localparam MIDLE=0,MLOOK=1,MREAD_WAIT=2,MANSWER=3,MWRITE_WAIT=4;
 reg host_read,host_write,polled,acked,host_fault,sdinfo_ok;reg [24:0] image_size_low;reg image_too_large;wire [63:0] image_size={39'b0,image_size_low};
 wire a_size_supported=image_size==163840 || image_size==184320 || image_size==327680 || image_size==368640;reg [3:0] info_count;
 reg [9:0] sector_count;reg sector_bad;
 reg flush_requested;
 wire fill_byte=user_byte && command==8'h17 && host_read && polled && acked && count<512;
 wire cache_store=media_state==MANSWER && pending_write && !host_write && !mount_event;
 wire cache_we=fill_byte || cache_store;
 wire [8:0] cache_a=fill_byte ? count[8:0]:pending_offset;
 always @(posedge clk)begin
  cache_q<=cache[cache_a];
  if(cache_we)cache[cache_a]<=fill_byte ? rx_data:pending_data;
 end
 always @(posedge sck)if(sector_clock_enable)sector_q<=cache[sector_address];
 assign arm_read=host_read;assign arm_write=host_write;assign arm_lba={16'b0,cache_lba};assign arm_unit=cache_unit;
 assign media_ready=!pending && !media_rsp_valid && media_state==MIDLE && !flush_requested && !mount_event && !reset;
 assign media_deleted=0;
 // Images changed under a running program. A floppy disk takes a while to
 // change: the drive stays empty for EMPTY_CLOCKS, longer than DOS keeps
 // retrying, so that whatever was in progress on the old disk fails and
 // nothing of it reaches the new one. The hard disk does not answer until the
 // PC is restarted, because the system keeps its tables in memory.
 reg [1:0] taken_out,inserted;reg [$clog2(EMPTY_CLOCKS)-1:0] empty_timer;
 reg hd_changed,hd_used;
 wire refused=media_unit==2 && hd_changed;
 // A request waits for as long as the card takes: the firmware reads the card
 // between reading the request and answering it, so an answer can be late but
 // not lost, and one that was given up would reach the next request. The
 // controllers have their own time limits and drop an answer that comes after
 // them. A transfer that breaks the protocol fails its request and those that
 // follow, until the PC is restarted or an image is mounted. A sector carries
 // no address: one that comes before the firmware has asked for the request in
 // hand belongs to an earlier one and is not taken.
 task automatic media_fail;
  begin
   pending<=0;media_state<=MIDLE;
   media_rsp_valid<=pending || (media_rsp_valid && !media_rsp_ready);
   if(!media_rsp_valid)begin media_rdata<=0;media_error<=1;end
   host_read<=0;host_write<=0;polled<=0;acked<=0;cache_valid<=0;cache_dirty<=0;
  end
 endtask
 wire settings_mount=mount_event && rx_data==3 && sdinfo_ok && image_size==512;
 always @(posedge clk)begin
  if(reset)begin
   command<=0;channel<=0;count<=0;file_index<=0;downloading<=0;download_bad<=0;download_hd<=0;download_font<=0;option_sum<=0;bios_expected<=0;bios_byte_count<=0;
   font_bytes<=0;byte_total<=0;pack_index<=0;packed_word<=0;crc<=32'hffffffff;expected_crc<=0;word_index<=0;
   load_state<=LIDLE;verify_lane<=0;verify_word<=0;bios_ready<=0;hd_rom_ready<=0;hd_selected<=0;audio_fm_enable<=1;audio_speaker_enable<=1;memory_640_selected<=0;warm_reset<=0;settings_load<=0;run_enable<=0;
   monitor_mono<=0;drive_sounds_enabled<=0;floppy_volume<=0;hd_volume<=0;ems_selected<=0;floppy_b_selected<=1;floppy_b_40_selected<=0;disk_fast<=0;video_fast<=0;b_applied<=1;config_safe_seen<=0;config_target<=1;config_state<=0;drive_config_next<=0;config_checksum_next<=0;
   font_configuration<=2'd3;bios_language_links<=3'd7;management_error<=0;menu_reset<=0;protect_off<=0;seed_index<=0;osd_enabled<=0;
   firmware_scandoubler_disable<=1;csync_disable<=0;
   mounted_units<=0;sectors_a<=0;sectors_b<=0;sectors_hd<=0;cache_valid<=0;cache_dirty<=0;cache_lba<=0;cache_unit<=0;pending<=0;pending_write<=0;pending_lba<=0;pending_unit<=0;pending_offset<=0;pending_data<=0;
   media_state<=MIDLE;host_read<=0;host_write<=0;polled<=0;acked<=0;host_fault<=0;sdinfo_ok<=0;image_size_low<=0;image_too_large<=0;info_count<=0;sector_count<=0;sector_bad<=0;
   media_rsp_valid<=0;media_rdata<=0;media_error<=0;flush_requested<=0;taken_out<=0;inserted<=0;empty_timer<=0;hd_changed<=0;hd_used<=0;
  end else begin
   warm_reset<=0;settings_load<=settings_mount;
   if(configuration_safe)config_safe_seen<=1;
   // A settings file brings its own drive count, which is compared with the
   // menu once the file has been read.
   if(settings_busy && config_state==0)b_applied<=rtc_drive_config[6];
   if(seed_index[6] && config_state==0 && config_safe_seen && !settings_busy)begin
    if(b_applied!=floppy_b_selected)begin
     config_target<=floppy_b_selected;
     drive_config_next<={rtc_drive_config[7],floppy_b_selected,rtc_drive_config[5:0]};
     config_checksum_next<=rtc_config_checksum + rtc_drive_config - {rtc_drive_config[7],floppy_b_selected,rtc_drive_config[5:0]};
     config_state<=1;
    end else config_safe_seen<=0;
   end
   if(seed_index[6] && rtc_seed_valid && rtc_seed_ready)begin
    if(config_state==1)config_state<=2;
    else begin config_state<=0;b_applied<=config_target;end
   end
   run_enable<=!config_pending && bios_ready && font_ready && !font_busy && !font_error && seed_index[6] && load_state==LIDLE && !downloading && !menu_reset && !overflow;
   if(warm_reset)flush_requested<=1;
   if(|taken_out)begin
    if(32'(empty_timer)==EMPTY_CLOCKS-1)begin
     if(taken_out[0])mounted_units[0]<=inserted[0];
     if(taken_out[1])mounted_units[1]<=inserted[1];
     taken_out<=0;
    end else empty_timer<=empty_timer+1'b1;
   end
   if(machine_reset)begin hd_changed<=0;hd_used<=0;end
   if(machine_reset || mount_event)host_fault<=0;
   if(flush_requested && media_state==MIDLE && !pending && !media_rsp_valid)begin
    flush_requested<=0;
    if(cache_dirty)begin host_write<=1;polled<=0;acked<=0;media_state<=5;end
   end
   if(!seed_index[6] && rtc_seed_valid && rtc_seed_ready)seed_index<=seed_index+1'b1;
   if(media_rsp_valid && media_rsp_ready)media_rsp_valid<=0;
   if(overflow)begin bios_ready<=0;download_bad<=1;management_error<=1;end
   if(load_valid && load_ready)load_state<=(load_state==LWRITE || !LOAD_VERIFY) ? LWRITE_WAIT:LREAD_WAIT;
   if(load_rsp_valid && load_rsp_ready)begin
    if(load_state==LWRITE_WAIT)begin load_state<=LIDLE;word_index<=word_index+1'b1;end
    else if(LOAD_VERIFY)begin verify_word<=load_rdata;verify_lane<=0;load_state<=LCHECK;end
   end
   if(LOAD_VERIFY && load_state==LCHECK)begin
    crc<=next_crc;verify_word<=verify_word>>8;verify_lane<=verify_lane+1'b1;
    if(verify_lane==3)begin
     if(word_index==(download_hd ? 1023:4095))begin
      load_state<=LIDLE;
      if(download_hd)hd_rom_ready<=next_crc==expected_crc && !download_bad && !overflow;
      else bios_ready<=next_crc==expected_crc && !download_bad && !overflow;
      if(next_crc!=expected_crc)management_error<=1;
     end else begin word_index<=word_index+1'b1;load_state<=LREAD;end
    end
   end
   if(take)begin
    if(rx_sof)begin
     command<=rx_data;channel<=rx_channel;count<=0;
     // Native ARM ORs bit1 (keyboard capture) into enable: 41h or 43h.
     if(rx_channel==1 && rx_data[7:2]==6'b010000)osd_enabled<=rx_data[0];
     if(rx_channel==2 && rx_data==8'h16 && (host_read || host_write))polled<=1;
     if(rx_channel==2 && rx_data==8'h1d)begin image_size_low<=0;image_too_large<=0;info_count<=0;sdinfo_ok<=0;end
     if(rx_channel==2 && (rx_data==8'h17 || rx_data==8'h18))begin sector_count<=0;sector_bad<=0;end
    end else begin
     if(count!=4095)count<=count+1'b1;
     if(data_byte && command==8'h55 && count==0 && !downloading)file_index<=rx_data;
     if(data_byte && command==8'h53 && count==0)begin
      if(rx_data!=0)begin
       warm_reset<=1;download_font<=font_index;
       if(font_index)begin
        downloading<=1;font_bytes<=0;
       end else begin
        download_hd<=option_index;option_sum<=0;
        if(option_index)hd_rom_ready<=0;else bios_ready<=0;
        downloading<=bios_index || option_index;download_bad<=!(bios_index || option_index);
        byte_total<=0;pack_index<=0;packed_word<=0;word_index<=0;crc<=32'hffffffff;
        if(!(bios_index || option_index))management_error<=1;
       end
      end else begin
       downloading<=0;
       if(download_font)begin /* BRAM count/CRC/readback belongs to the font loader. */ end
       else if(downloading && !download_bad && byte_total==(download_hd ? 4096:16384) && pack_index==0 && !overflow && (!download_hd || option_sum==0))begin
        if(!download_hd)bios_byte_count<=byte_total;
        if(LOAD_VERIFY)begin
         expected_crc<=crc;if(!download_hd)bios_expected<=crc;
         crc<=32'hffffffff;word_index<=0;load_state<=LREAD;
        end else if(download_hd)hd_rom_ready<=1;else bios_ready<=1;
       end else begin if(download_hd)hd_rom_ready<=0;else bios_ready<=0;management_error<=1;end
      end
     end
     if(font_byte)font_bytes<=font_bytes+1'b1;
     if(bios_byte)begin
      if(byte_total>=(download_hd ? 4096:16384))begin download_bad<=1;management_error<=1;end
      else begin
       byte_total<=byte_total+1'b1;if(LOAD_VERIFY)crc<=next_crc;
       if(download_hd)begin
        option_sum<=option_sum+rx_data;
        if((byte_total==0 && rx_data!=8'h55) || (byte_total==1 && rx_data!=8'haa) || (byte_total==2 && rx_data!=8'd8))download_bad<=1;
       end
       packed_word<={rx_data,packed_word[31:8]};pack_index<=pack_index+1'b1;
       if(pack_index==3)load_state<=LWRITE;
      end
     end
     // UIO_BUT_SW, native MiST/SiDi firmware: bit4 disables doubling,
     // bit6 requests separate sync in 15kHz. Not guest status/menu bits.
     if(user_byte && command==8'h01 && count==0)begin
      firmware_scandoubler_disable<=rx_data[4];csync_disable<=rx_data[6];
     end
     if(user_byte && (command==8'h15 || command==8'h1e) && count==0)begin
      menu_reset<=rx_data[0];protect_off[0]<=rx_data[1];font_configuration<=~rx_data[3:2];hd_selected<=rx_data[7];
      // LK1..3 are presented in the printer status register's complement
      // polarity. ROS language order is TR1 section 3.1; change takes effect
      // when firmware next reads the links (reset to restart the POST).
      bios_language_links<=~rx_data[6:4];
      if((rx_data[0] && !menu_reset) || rx_data[7]!=hd_selected || ~rx_data[6:4]!=bios_language_links)warm_reset<=1;
     end
     if(user_byte && (command==8'h15 || command==8'h1e) && count==1)begin
      audio_fm_enable<=!rx_data[0];
      // Bits 9 and 12 (rx_data[1], rx_data[4]) are reserved and not read.
      audio_speaker_enable<=!rx_data[2];memory_640_selected<=rx_data[3];disk_fast<=rx_data[5];ems_selected<=rx_data[6];drive_sounds_enabled<=rx_data[7];
      if(rx_data[6]!=ems_selected || rx_data[3]!=memory_640_selected || rx_data[5]!=disk_fast)warm_reset<=1;
     end
     if(user_byte && command==8'h1e && count==2)begin
      // Menu order Normal,High,Low,Off; the player takes Normal,Low,High,Off.
      floppy_volume<={rx_data[0],rx_data[1]};hd_volume<={rx_data[2],rx_data[3]};monitor_mono<=rx_data[4];
      protect_off[2:1]<=rx_data[6:5];video_fast<=rx_data[7];
     end
     if(user_byte && command==8'h1e && count==3)begin
      // Drive B, bits 27:26 in menu order 720K, 360K, Off (3 is taken as Off).
      // Bits 25:24 (rx_data[1:0]) are reserved and not read.
      floppy_b_selected<=!rx_data[3];floppy_b_40_selected<=rx_data[3:2]==2'd1;
      if(!rx_data[3]!=floppy_b_selected || (rx_data[3:2]==2'd1)!=floppy_b_40_selected)warm_reset<=1;
     end
     if(user_byte && command==8'h23 && count==0 && (host_read || host_write) && polled)begin
      if(rx_data=={6'b0,cache_unit})acked<=1;
      else begin host_fault<=1;management_error<=1;media_fail();end
     end
     if(user_byte && command==8'h1d)begin
      if(count<3)image_size_low[count[1:0]*8+:8]<=rx_data;
      else if(count==3)begin image_size_low[24]<=rx_data[0];if(|rx_data[7:1])image_too_large<=1;end
      else if(count<8 && rx_data!=0)image_too_large<=1;
      if(count<16)info_count<=info_count+1'b1;
     end
     if(mount_event)begin
      if(rx_data==2 && hd_used)hd_changed<=1;
      if(rx_data==2 || settings_mount)warm_reset<=1;
      // Native MiST sends the image's 64-bit size before its full-byte slot.
      // Other mounted units and their pending/held responses stay independent.
      case(rx_data)
       0:begin
        if(mounted_units[0] || taken_out[0])begin
         mounted_units[0]<=0;taken_out[0]<=1;inserted[0]<=sdinfo_ok && a_size_supported;
         empty_timer<=0;
        end else mounted_units[0]<=sdinfo_ok && a_size_supported;
        // Explicit constants retain narrow storage after synthesis.
        case(image_size)
         163840:sectors_a<=16'd320;184320:sectors_a<=16'd360;
         327680:sectors_a<=16'd640;368640:sectors_a<=16'd720;
         default:sectors_a<=0;
        endcase
       end
       1:begin
        if(mounted_units[1] || taken_out[1])begin
         mounted_units[1]<=0;taken_out[1]<=1;inserted[1]<=sdinfo_ok && (image_size==737280 || image_size==368640);
         empty_timer<=0;
        end else mounted_units[1]<=sdinfo_ok && (image_size==737280 || image_size==368640);
        sectors_b<=image_size==737280 ? 1440:image_size==368640 ? 720:0;end
       2:begin mounted_units[2]<=sdinfo_ok && (image_size==10653696 || image_size==21411840);sectors_hd<=image_size==10653696 ? 20808:image_size==21411840 ? 41820:0;end
       default:mounted_units[3]<=settings_mount;
      endcase
      if(!sdinfo_ok || (image_size!=0 &&
       !(rx_data==0 && a_size_supported) &&
       !(rx_data==1 && (image_size==737280 || image_size==368640)) &&
       !(rx_data==2 && (image_size==10653696 || image_size==21411840)) && !settings_mount))management_error<=1;
      if((cache_valid && cache_unit==rx_data[1:0]) || (pending && pending_unit==rx_data[1:0]) ||
         ((host_read || host_write) && cache_unit==rx_data[1:0]))begin
       if(cache_dirty)management_error<=1; // old ARM file already replaced: never claim a flush.
       media_fail();
      end
     end
     if(user_byte && (command==8'h17 || command==8'h18))begin
      if(sector_count<513)sector_count<=sector_count+1'b1;
      if(count>=512 || !polled || !acked || !(command==8'h17 ? host_read:host_write))sector_bad<=1;
     end
    end
   end
   if(frame_end)begin
    if(channel==2 && command==8'h1d)sdinfo_ok<=count==16 && !image_too_large;
    if(channel==2 && command==8'h17 && host_read && polled)begin
     if(acked && sector_count==512 && !sector_bad)begin host_read<=0;cache_valid<=1;media_state<=MLOOK;polled<=0;acked<=0;end
     else begin management_error<=1;media_fail();end
    end
    if(channel==2 && command==8'h18 && host_write && polled)begin
     if(acked && sector_count==512 && !sector_bad)begin
      host_write<=0;cache_dirty<=0;polled<=0;acked<=0;
      if(media_state==MWRITE_WAIT)begin media_rsp_valid<=1;media_rdata<=0;media_error<=0;pending<=0;media_state<=MIDLE;end
      else if(media_state==5)media_state<=MIDLE;
      else begin cache_lba<=pending_lba;cache_unit<=pending_unit;host_read<=1;cache_valid<=0;media_state<=MREAD_WAIT;end
     end else begin management_error<=1;media_fail();end
    end
   end
   if(media_valid && media_ready)begin
    pending<=1;pending_write<=media_write;pending_lba<=media_lba[15:0];pending_unit<=media_unit;pending_offset<=media_offset;pending_data<=media_wdata;media_state<=MLOOK;
    if(host_fault || !mounted_units[media_unit] || media_lba>={16'b0,requested_sectors} || media_mark_deleted ||
       refused || (media_write && media_offset==0 && unit_write_protected[media_unit]))begin
     pending<=0;media_rsp_valid<=1;media_rdata<=0;media_error<=1;media_state<=MIDLE;
    end else if(media_unit==2)hd_used<=1;
   end
   if(media_state==MLOOK && !mount_event)begin
    if(cache_valid && cache_unit==pending_unit && cache_lba==pending_lba)media_state<=MANSWER;
    else begin
     polled<=0;acked<=0;media_state<=MREAD_WAIT;
     if(cache_dirty)host_write<=1;
     else begin cache_lba<=pending_lba;cache_unit<=pending_unit;host_read<=1;cache_valid<=0;end
    end
   end
   if(media_state==MANSWER && !mount_event)begin
    if(pending_write)begin
     cache_dirty<=1;
     if(pending_offset==511)begin host_write<=1;polled<=0;acked<=0;media_state<=MWRITE_WAIT;end
     else begin pending<=0;media_rsp_valid<=1;media_rdata<=0;media_error<=0;media_state<=MIDLE;end
    end else begin pending<=0;media_rsp_valid<=1;media_rdata<=cache_q;media_error<=0;media_state<=MIDLE;end
   end
  end
 end
endmodule
