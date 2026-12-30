// SPDX-License-Identifier: GPL-3.0-or-later
// Amstrad PC1512, with the official MiSTer sys_top as the physical top.
module emu(
 `include "sys/emu_ports.vh"
);
 `include "build_id.v"
 `include "pc1512_about.vh"
 `define PC1512_ABOUT_LINE "P4-,"
 `define PC1512_ABOUT_BLANK "P4-;"
 `define PC1512_ABOUT_BOARD "MiSTer"
 `define PC1512_ABOUT_THIRD_PARTY "JTOPL2/JT8051 by Jotego"
 // Status bits, the same as the SiDi menu (rtl/pc1512_mist_spi.sv) up to 27:
 //  0 Reset                   1 Protect A               3:2 Charset
 //  6:4 Language              7 HD controller           8 AdLib (SiDi only)
 //  10 Speaker                11 RAM                    12 reserved
 //  13 Disk timing            14 EMS 2 MB               15 Drive sounds
 //  17:16 Floppy volume       19:18 HD volume           20 Monitor
 //  21 Protect B              22 Protect C              23 Video memory speed
 //  25:24 reserved                                   27:26 Drive B
 // MiSTer only (pc1512_mister_manager):
 //  33:32 Sound card          34 SB port                36:35 SB IRQ
 //  38 MPU-401                39 SB DSP version
 //  28 8087
 // Reserved: 37 (the Sound Blaster DMA is fixed on channel 1).
 // Unused: 8, 9, 29-31 and 40-127.
 // Menu mask: H0 Floppy B 720K, H1 Hard disk C:, H2 Floppy B 360K; the two
 // drive B lines mount the same image slot, S1.
 // The second field makes MiSTer offer UART mode in its system menu: the
 // serial port, up to its 115,200 baud, and MIDI for the MPU-401.
 localparam CONF_STR={
  "PC1512;UART115200:57600:38400:19200:9600:4800:2400:1200:300,MIDI;",
  "S0,IMG,Floppy A 360K;",
  "H0S1,IMG,Floppy B 720K;",
  "H2S1,IMG,Floppy B 360K;",
  "H1S2,HDFHD2IMG,Hard disk C:;",
  "-;",
  "P1,Machine;",
  "P1F0,ROM,Load BIOS;",
  "P1F4,ROM,Load font;",
  "P1O[11],RAM,512 KB,640 KB;",
  "P1O[28],8087,No,Yes;",
  "P1O[6:4],Language,English,German,French,Spanish,Danish,Swedish,Italian,Diagnostic;",
  "P1O[3:2],Charset,Default,Alt1,Alt2,Alt3;",
  "P1O[20],Monitor,PC-CM,PC-MM;",
  "P1O[14],EMS 2 MB,Off,On;",
  "P1O[23],Video memory speed,Original,Fast;",
  "P1SC3,NVR,Settings file;",
  "P2,Drives;",
  "P2O[27:26],Drive B,720K,360K,Off;",
  "P2O[7],HD controller,Off,On;",
  "P2O[1],Protect A,On,Off;",
  "P2O[21],Protect B,On,Off;",
  "P2O[22],Protect C,On,Off;",
  "P2O[13],Disk timing,Original,Fast;",
  "P2F3,ROM,HD controller ROM;",
  "P3,Audio;",
  "P3O[10],Speaker,On,Off;",
  "P3O[33:32],Sound card,AdLib,None,Sound Blaster;",
  "P3O[34],SB port,220h,240h;",
  "P3O[36:35],SB IRQ,7,5,3;",
  "P3O[39],SB DSP version,2.02,2.01;",
  "P3F5,ROMBIN,Load DSP firmware;",
  "P3O[38],MPU-401 330h,Off,On;",
  "P3O[15],Drive sounds,Off,On;",
  "P3O[17:16],Floppy volume,Normal,High,Low,Off;",
  "P3O[19:18],HD volume,Normal,High,Low,Off;",
  "P4,About;",
  `PC1512_ABOUT_HEAD,
  `PC1512_ABOUT_SOUNDS,
  "P4-,MiSTer framework: Sorgelig;",
  `PC1512_ABOUT_README,
  `PC1512_ABOUT_TAIL,
  "R[0],Reset;",
  "V,v",`BUILD_DATE
 };
 assign ADC_BUS='z;
 assign USER_OUT='1;
 assign {SD_SCK,SD_MOSI,SD_CS}='z;
 assign {DDRAM_CLK,DDRAM_BURSTCNT,DDRAM_ADDR,DDRAM_DIN,DDRAM_BE,DDRAM_RD,DDRAM_WE}='0;
 assign {VGA_SL,VGA_F1,VGA_SCALER,VGA_DISABLE,HDMI_FREEZE,HDMI_BLACKOUT,HDMI_BOB_DEINT}='0;
 assign AUDIO_S=1;assign AUDIO_MIX=3;assign LED_POWER=0;assign BUTTONS=0;
 assign VIDEO_ARX=13'd4;assign VIDEO_ARY=13'd3;

 wire clk,memory_clk,forwarded,capture_clk,locked;
 pll pll(.refclk(CLK_50M),.rst(1'b0),.outclk_0(clk),.outclk_1(forwarded),
         .outclk_2(capture_clk),.outclk_3(memory_clk),.locked(locked));
 reg [2:0] release_pipe=0;
 always @(posedge clk or negedge locked)
  if(!locked)release_pipe<=0;else release_pipe<={release_pipe[1:0],1'b1};
 wire cold_reset=!release_pipe[2];
 reg [1:0] reset_sync=3,focus_sync=0;
 always @(posedge clk)begin reset_sync<={reset_sync[0],RESET};focus_sync<={focus_sync[0],OSD_STATUS};end
 wire [127:0] host_status;
 wire [15:0] status_menumask;
 /* verilator lint_off UNUSEDSIGNAL */ wire [1:0] buttons; /* verilator lint_on UNUSEDSIGNAL */
 wire host_reset=reset_sync[1] || host_status[0] || buttons[1];
 wire host_focus=focus_sync[1];
 wire [10:0] ps2_key;
 wire [24:0] ps2_mouse;
 wire [31:0] joystick_0,joystick_1;
 wire ioctl_download,ioctl_wr,ioctl_wait;
 wire [15:0] ioctl_index,ioctl_dout;
 wire [26:0] ioctl_addr;
 wire [3:0] img_mounted,sd_rd,sd_wr,sd_ack;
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
 wire forced_scandoubler;
 wire [64:0] host_time;
 hps_io #(.CONF_STR(CONF_STR),.VDNUM(4),.WIDE(1)) hps_io(
  .clk_sys(clk),.HPS_BUS(HPS_BUS),.EXT_BUS(ext_bus),.RTC(host_time),.status(host_status),.buttons(buttons),
  .ps2_key(ps2_key),.ps2_mouse(ps2_mouse),.joystick_0(joystick_0),.joystick_1(joystick_1),
  .ioctl_download(ioctl_download),.ioctl_wr(ioctl_wr),.ioctl_wait(ioctl_wait),
  .ioctl_index(ioctl_index),.ioctl_addr(ioctl_addr),.ioctl_dout(ioctl_dout),
  .img_mounted(img_mounted),.img_readonly(img_readonly),.img_size(img_size),
  .sd_rd(sd_rd),.sd_wr(sd_wr),.sd_ack(sd_ack),.sd_lba(host_lba),.sd_blk_cnt(host_blocks),
  .sd_buff_addr(sd_buff_addr),.sd_buff_dout(sd_buff_dout),.sd_buff_wr(sd_buff_wr),.sd_buff_din(host_din),
  .status_in(128'b0),.status_set(1'b0),.status_menumask(status_menumask),.info_req(1'b0),.info(8'b0),
  .ioctl_upload_req(1'b0),.ioctl_upload_index(8'b0),.ioctl_din(16'b0),.new_vmode(1'b0),.video_rotated(1'b0),
  .forced_scandoubler(forced_scandoubler));

 wire [12:0] native_address;
 wire [1:0] native_mask,pin_mask;
 wire [15:0] dq_o,dq_i;
 wire dq_oe;
 pc1512_mister_sdram_phy phy(.capture_clk(capture_clk),.forwarded(forwarded),
  .dq_o(dq_o),.dq_oe(dq_oe),.dq_i(dq_i),.SDRAM_DQ(SDRAM_DQ),.SDRAM_CLK(SDRAM_CLK));
 mister_sdram_pins memory_pins(.address(native_address),.mask(native_mask),.ras_n(SDRAM_nRAS),
  .sdram_address(SDRAM_A),.sdram_mask(pin_mask));
 assign {SDRAM_DQMH,SDRAM_DQML}=pin_mask;

 /* verilator lint_off UNUSEDSIGNAL */ wire bios_ready,font_ready,management_error,fault,initialized,video_error; /* verilator lint_on UNUSEDSIGNAL */
 wire [14:0] bios_bytes;
 wire [1:0] font_configuration;
 wire [2:0] bios_language_links;
 /* verilator lint_off UNUSEDSIGNAL */ wire video_ce,hsync_n,vsync_n,tv_blank; /* verilator lint_on UNUSEDSIGNAL */
 wire [9:0] beam_x;
 wire [8:0] beam_y;
 wire [5:0] red,green,blue;
 wire signed [15:0] audio_pcm;
 // The UART to the HPS serves the serial port, or MIDI (MidiLink) while the
 // MPU-401 is active.
 wire midi_tx,midi_active,com_tx;
 pc1512_mister_service service(.host_time(host_time),.memory_clk(memory_clk),.clk(clk),.cold_reset(cold_reset),
  .status_menumask(status_menumask),
  .font_quadrant(font_configuration),.font_configuration(font_configuration),.bios_language_links(bios_language_links),
  .host_status(host_status),.host_reset(host_reset),.host_focus(host_focus),
  .ioctl_download(ioctl_download),.ioctl_wr(ioctl_wr),.ioctl_index(ioctl_index),.ioctl_dout(ioctl_dout),
  .ioctl_addr(ioctl_addr),.ioctl_wait(ioctl_wait),.img_mounted(img_mounted),.sd_ack(sd_ack),
  .img_readonly(img_readonly),.img_size(img_size),.sd_rd(sd_rd),.sd_wr(sd_wr),.sd_lba(sd_lba),
  .sd_buff_addr(sd_buff_addr),.sd_buff_dout(sd_buff_dout),.sd_buff_wr(sd_buff_wr),.sd_buff_din(sd_buff_din),
  .ps2_key(ps2_key),.ps2_mouse(ps2_mouse),.joystick_0(joystick_0),.joystick_1(joystick_1),
  .uart_sin(midi_active || UART_RXD),.uart_cts_n(UART_CTS),.uart_dsr_n(UART_DSR),.uart_ri_n(1'b1),.uart_dcd_n(1'b1),
  .uart_sout(com_tx),.uart_rts_n(UART_RTS),.uart_dtr_n(UART_DTR),
  .parallel_busy(1'b0),.parallel_ack_n(1'b1),.parallel_paper_out(1'b0),.parallel_selected(1'b1),.parallel_error_n(1'b1),
  .parallel_control_asserted(4'b0),.parallel_link_value(bios_language_links),
  .bios_ready(bios_ready),.font_ready(font_ready),.bios_bytes(bios_bytes),.management_error(management_error),.fault(fault),
  .initialized(initialized),.video_error(video_error),.audio_pcm(audio_pcm),
  .video_ce(video_ce),.hsync_n(hsync_n),.vsync_n(vsync_n),.tv_blank(tv_blank),.red(red),.green(green),.blue(blue),
  .beam_x(beam_x),.beam_y(beam_y),
  .sd_address(native_address),.sd_bank(SDRAM_BA),.sd_cs_n(SDRAM_nCS),.sd_ras_n(SDRAM_nRAS),
  .sd_cas_n(SDRAM_nCAS),.sd_we_n(SDRAM_nWE),.sd_cke(SDRAM_CKE),.sd_dqm(native_mask),
  .dq_o(dq_o),.dq_oe(dq_oe),.dq_i(dq_i),.midi_tx(midi_tx),.midi_active(midi_active),.midi_rx(!midi_active || UART_RXD));
 assign UART_TXD=midi_active ? midi_tx:com_tx;

 reg error_service;
 always @(posedge clk) if(cold_reset)error_service<=0;else error_service<=fault || management_error;
 wire presented_ce,presented_hs,presented_vs,presented_de;
 wire [7:0] presented_r,presented_g,presented_b;
 pc1512_mister_video presentation(.clk(clk),.reset(cold_reset),.bios_ready(bios_ready && font_ready),
  .error_status(error_service),.bios_bytes(bios_bytes),.beam_x(beam_x),.beam_y(beam_y),
  .ce_in(video_ce),.hs_n(hsync_n),.vs_n(vsync_n),.red_in(red),.green_in(green),.blue_in(blue),
  .ce(presented_ce),.hs(presented_hs),.vs(presented_vs),.de(presented_de),.red(presented_r),.green(presented_g),.blue(presented_b));
 // HDMI (through the scaler), the analog output and Direct Video all take
 // this raster: 15.7 kHz, or 31.5 kHz with every line sent twice when the
 // framework asks for the scan doubler (forced_scandoubler).
 wire pixel_clk,pixel_locked;
 pc1512_mister_pixel_clock video_clock(.refclk(CLK_50M),.pixel_clk(pixel_clk),.locked(pixel_locked));
 assign CLK_VIDEO=pixel_clk;
 pc1512_mister_analog analog(.clk(clk),.pixel_clk(pixel_clk),.reset(cold_reset || !pixel_locked),
  .forced_scandoubler(forced_scandoubler),
  .ce_in(presented_ce),.hs_in(presented_hs),.vs_in(presented_vs),.de_in(presented_de),
  .red_in(presented_r),.green_in(presented_g),.blue_in(presented_b),
  .ce(CE_PIXEL),.hs(VGA_HS),.vs(VGA_VS),.de(VGA_DE),.red(VGA_R),.green(VGA_G),.blue(VGA_B),.line_double());
 assign AUDIO_L=cold_reset ? 16'b0 : audio_pcm;
 assign AUDIO_R=AUDIO_L;
 assign LED_USER=!(bios_ready && font_ready) || error_service;
 assign LED_DISK={1'b0,(|sd_rd) || (|sd_wr) || (|sd_ack)};
endmodule
