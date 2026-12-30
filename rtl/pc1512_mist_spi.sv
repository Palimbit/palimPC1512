// SPDX-License-Identifier: GPL-3.0-or-later
// MiST SPI endpoint. Modes 0 and 3; SCK clocks RX/TX directly.
// Only command facts are derived from the separately identified ARM firmware.
module pc1512_mist_spi(
 input wire clk,reset,sck,mosi,ss_data_n,ss_osd_n,ss_user_n,
 output wire miso,
 output wire rx_valid,input wire rx_ready,output wire [7:0] rx_data,
 output wire [1:0] rx_channel,output wire rx_sof,output wire frame_end,
 output wire overflow,
 input wire sector_read,sector_write,input wire [1:0] sector_unit,input wire [31:0] sector_lba,
 output wire [8:0] sector_address,input wire [7:0] sector_data,
 output wire sector_clock_enable
);
 wire sck_rx;
 pc1512_spi_rx_clock rx_clock(.source(sck),.receive(sck_rx));
 // Native MiST menu: an option names its first and last status bit by one
 // character each (0-9, A-Z = 10-35). A "-" line is empty, so the About
 // page shows its text as entries that pulse status bit 31, which is unused.
 // Status bits, the same on MiSTer (O[n]):
 //  0 Reset (T0)              1 Protect A (1)          3:2 Charset (23)
 //  6:4 Language (46)         7 HD controller (7)       8 AdLib (8)
 //  10 Speaker (A)            11 RAM (B)                12 reserved
 //  13 Disk timing (D)        14 EMS 2 MB (E)           15 Drive sounds (F)
 //  17:16 Floppy volume (GH)  19:18 HD volume (IJ)      20 Monitor (K)
 //  21 Protect B (L)         22 Protect C (M)
 //  23 Video memory speed (N) 25:24 reserved
 //  27:26 Drive B (QR)        31 About text (V)
 //  Unused: 9 and 28-30.
 `include "build_id.v"
 `include "pc1512_about.vh"
 `define PC1512_ABOUT_LINE "P4TV,"
 `define PC1512_ABOUT_BLANK "P4-;"
 `define PC1512_ABOUT_BOARD "SiDi"
 `define PC1512_ABOUT_THIRD_PARTY "JTOPL2 by Jotego"
 localparam CONF={
  "PC1512;;",
  "S0U,IMG,Floppy A 360K;",
  "S1U,IMG,Floppy B;",
  "S2U,HDFHD2IMG,Hard disk C:;",
  "-;",
  "P1,Machine;",
  "P1F0,ROM,Load BIOS;",
  "P1F4,ROM,Load font;",
  "P1OB,RAM,512 KB,640 KB;",
  "P1O46,Language,English,German,French,Spanish,Danish,Swedish,Italian,Diagnostic;",
  "P1O23,Charset,Default,Alt1,Alt2,Alt3;",
  "P1OK,Monitor,PC-CM,PC-MM;",
  "P1OE,EMS 2 MB,Off,On;",
  "P1ON,Video memory speed,Original,Fast;",
  "P2,Drives;",
  "P2OQR,Drive B,720K,360K,Off;",
  "P2O7,HD controller,Off,On;",
  "P2O1,Protect A,On,Off;",
  "P2OL,Protect B,On,Off;",
  "P2OM,Protect C,On,Off;",
  "P2OD,Disk timing,Original,Fast;",
  "P2F3,ROM,HD controller ROM;",
  "P1S3U,HD3NVR,Settings file;",
  "P3,Audio;",
  "P3O8,AdLib,On,Off;",
  "P3OA,Speaker,On,Off;",
  "P3OF,Drive sounds,Off,On;",
  "P3OGH,Floppy volume,Normal,High,Low,Off;",
  "P3OIJ,HD volume,Normal,High,Low,Off;",
  "P4,About;",
  `PC1512_ABOUT_HEAD,
  `PC1512_ABOUT_SOUNDS,
  `PC1512_ABOUT_README,
  `PC1512_ABOUT_TAIL,
  "T0,Reset;",
  "V,v",`BUILD_DATE,";"
 };
 localparam integer CONF_LEN=$bits(CONF)/8;
 reg [7:0] config_rom[0:1023];reg [7:0] config_q;
 initial for(integer i=0;i<1024;i=i+1)config_rom[i]=i<CONF_LEN ? 8'(CONF>>((CONF_LEN-1-i)*8)):8'b0;
`ifndef SYNTHESIS
 initial if(CONF_LEN>1023)$fatal(1,"menu string does not fit the 1024-byte menu memory");
`endif
 // The select lines clear the SPI shifter asynchronously and are also read as
 // data, and the receiver reset is released through a synchronizer on the SPI
 // clock. Both are intended.
 /* verilator lint_off SYNCASYNCNET */
 wire selected=!(ss_data_n && ss_osd_n && ss_user_n);
 wire [1:0] channel=!ss_user_n ? 2'd2:!ss_osd_n ? 2'd1:2'd0;
 /* verilator lint_off UNUSEDSIGNAL */ reg [2:0] bit_count;reg [7:0] shift,command;reg first; /* verilator lint_on UNUSEDSIGNAL */
 reg [10:0] byte_count;
 reg [5:0] wr_binary;(* preserve,dont_merge *) reg [5:0] wr_gray;
 (* altera_attribute="-name SYNCHRONIZER_IDENTIFICATION FORCED_IF_ASYNCHRONOUS" *) reg [5:0] rd_meta,rd_sync;
 (* altera_attribute="-name SYNCHRONIZER_IDENTIFICATION FORCED_IF_ASYNCHRONOUS" *) reg [1:0] sck_reset_pipe=2'b11;
 always @(posedge sck_rx or posedge reset)
  if(reset)sck_reset_pipe<=2'b11;else sck_reset_pipe<={sck_reset_pipe[0],1'b0};
 wire sck_reset=sck_reset_pipe[1];
 /* verilator lint_on SYNCASYNCNET */
 reg overflow_sck;
 reg [10:0] fifo[0:31];
 wire full=wr_gray=={~rd_sync[5:4],rd_sync[3:0]};
 wire [5:0] wr_next=wr_binary+1'b1;
 wire complete=selected && bit_count==7;
 always @(posedge sck_rx)if(complete)config_q<=config_rom[byte_count[9:0]];
 // A single shared SCK and mutually exclusive selects are the board contract.
 always @(posedge sck_rx or posedge sck_reset)begin
  if(sck_reset)begin wr_binary<=0;wr_gray<=0;rd_meta<=0;rd_sync<=0;overflow_sck<=0;end
  else begin
   rd_meta<=rd_gray;rd_sync<=rd_meta;
   if(complete)begin
    if(full)overflow_sck<=1;
    else begin fifo[wr_binary[4:0]]<={channel,first,shift[6:0],mosi};wr_binary<=wr_next;wr_gray<=(wr_next>>1)^wr_next;end
   end
  end
 end
 always @(posedge sck_rx or posedge reset or negedge selected)begin
  if(reset || !selected)begin bit_count<=0;shift<=0;command<=0;first<=1;byte_count<=0;end
  else begin
   shift<={shift[6:0],mosi};bit_count<=bit_count+1'b1;
   if(bit_count==7)begin
    if(first)command<={shift[6:0],mosi};first<=0;
    if(byte_count!=2047)byte_count<=byte_count+1'b1;
   end
  end
 end
 // Pending request and LBA remain stable until the ARM completes one sector.
 // Synchronize the qualifier, then sample the held bundle once per GET_SDSTAT.
 (* altera_attribute="-name SYNCHRONIZER_IDENTIFICATION FORCED_IF_ASYNCHRONOUS" *) reg read_meta,read_sync,write_meta,write_sync;
 reg request_read,request_write;reg [1:0] request_unit;reg [31:0] request_lba;
 always @(posedge sck_rx or posedge sck_reset)begin
  if(sck_reset)begin read_meta<=0;read_sync<=0;write_meta<=0;write_sync<=0;request_read<=0;request_write<=0;request_unit<=0;request_lba<=0;end
  else begin
   read_meta<=sector_read;read_sync<=read_meta;write_meta<=sector_write;write_sync<=write_meta;
   if(complete && first && channel==2 && {shift[6:0],mosi}==8'h16)begin
    request_read<=read_sync;request_write<=write_sync;request_unit<=sector_unit;request_lba<=sector_lba;
   end
  end
 end
 reg [7:0] reply;
 always @*begin
  reply=0;
  if(first && channel==2)reply=8'ha4;
  else if(channel==2)case(command)
   8'h14:if(byte_count>=1 && byte_count<=11'(CONF_LEN))reply=config_q;
   8'h16:case(byte_count)
    1:reply=8'h64 | {6'b0,request_write,request_read};
    2:reply={6'b0,request_unit};3:reply=request_lba[31:24];4:reply=request_lba[23:16];
    5:reply=request_lba[15:8];6:reply=request_lba[7:0];
    default:reply=0;
   endcase
   8'h18:if(byte_count>=1 && byte_count<=512 && request_write)reply=sector_data;
   default:reply=0; // FEATS=0: virtual keyboard already implements typematic.
  endcase
 end
 reg tx_bit=1;
 always @(negedge sck or posedge reset or negedge selected)begin
  if(reset || !selected)tx_bit<=1;
  else tx_bit<=reply[7-bit_count];
 end
 // Direct launch register allows an IOE output register in the physical top.
 // The first probe MSB is one (A4); data/OSD discard their command-byte reply.
 // Rising capture / falling launch works with native ARM mode3 and mode0.
 assign miso=tx_bit;
 assign sector_address=byte_count[8:0];
 // On command completion address 0 is read, then one new byte per boundary.
 assign sector_clock_enable=complete && channel==2 &&
   ((first && {shift[6:0],mosi}==8'h18) || (!first && command==8'h18));

 reg [5:0] rd_binary;(* preserve,dont_merge *) reg [5:0] rd_gray;
 (* altera_attribute="-name SYNCHRONIZER_IDENTIFICATION FORCED_IF_ASYNCHRONOUS" *) reg [5:0] wr_meta,wr_sync;
 (* altera_attribute="-name SYNCHRONIZER_IDENTIFICATION FORCED_IF_ASYNCHRONOUS" *) reg overflow_meta,overflow_sync;
 reg [10:0] head;reg head_valid,read_pending;
 wire empty=rd_gray==wr_sync;
 (* altera_attribute="-name SYNCHRONIZER_IDENTIFICATION FORCED_IF_ASYNCHRONOUS" *) reg selected_meta,selected_sync;
 reg [2:0] quiet;
 reg active;
 wire boundary=head_valid && head[8] && active;
 assign frame_end=active && (boundary || (quiet==7 && !head_valid && !read_pending && empty));
 assign rx_valid=head_valid && !boundary;
 assign rx_channel=head[10:9];assign rx_sof=head[8];assign rx_data=head[7:0];
 assign overflow=overflow_sync;
 always @(posedge clk)begin
  if(reset)begin
   rd_binary<=0;rd_gray<=0;wr_meta<=0;wr_sync<=0;overflow_meta<=0;overflow_sync<=0;
   head<=0;head_valid<=0;read_pending<=0;selected_meta<=0;selected_sync<=0;quiet<=0;active<=0;
  end else begin
   wr_meta<=wr_gray;wr_sync<=wr_meta;overflow_meta<=overflow_sck;overflow_sync<=overflow_meta;
   selected_meta<=selected;selected_sync<=selected_meta;
   if(selected_sync)quiet<=0;else if(quiet!=7)quiet<=quiet+1'b1;
   if(!head_valid && !read_pending && !empty)begin head<=fifo[rd_binary[4:0]];read_pending<=1;end
   if(read_pending)begin head_valid<=1;read_pending<=0;end
   if(frame_end)active<=0;
   if(rx_valid && rx_ready)begin
    head_valid<=0;rd_binary<=rd_binary+1'b1;rd_gray<=((rd_binary+1'b1)>>1)^(rd_binary+1'b1);active<=1;
   end
  end
 end
endmodule
