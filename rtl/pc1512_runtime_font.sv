// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 rtzor (Palimbit). See LICENSE.
// User-supplied raw character ROM: no initial data or build-time font files.
// Loader writes and glyph reads both use the rising edge. A glyph read takes
// its address when fetch is high; bits then hold that glyph until the next
// fetch, so the read port doubles as the character's glyph register.
// LOAD_VERIFY=1 reads the font back and compares a CRC with the one of the
// transfer before reporting ready (board diagnosis). With 0 the font is
// accepted when its size and order are right, and bad data shows as bad glyphs.
module pc1512_runtime_font #(
`ifdef PC1512_LOAD_VERIFY
 parameter bit LOAD_VERIFY=1
`else
 parameter bit LOAD_VERIFY=0
`endif
)(
 input wire clk,reset,
 input wire load_start,load_finish,load_abort,load_valid,load_wide,
 input wire [26:0] load_address,input wire [15:0] load_data,
 output reg ready,error,output wire busy,
 input wire fetch,input wire [1:0] quadrant,input wire [7:0] character,input wire [2:0] row,
 output wire [7:0] bits
);
 localparam IDLE=0,LOAD=1,WAIT_READ=2,CHECK_LOW=3,CHECK_HIGH=4;
 reg [2:0] state;
 reg bad;reg [13:0] received;reg [11:0] verify_address;
 reg [31:0] stream_crc,read_crc;reg [7:0] verify_high;
 // Eight 4096x2 bit-plane stores each fit one M9K, so no deep-byte-bank mux
 // follows the glyph read.
 wire [15:0] loader_q,glyph_q;reg glyph_lane,glyph_ready;reg [7:0] pending_low;
 wire [1:0] increment=load_wide ? 2'd2:2'd1;
 wire accept=!reset && state==LOAD && load_valid && !bad &&
  load_address=={13'b0,received} && received<14'd8192 &&
  (!load_wide || (!load_address[0] && received<=14'd8190));
 wire verifying=LOAD_VERIFY && (state==WAIT_READ || state==CHECK_LOW || state==CHECK_HIGH);
 wire [11:0] address_a=verifying ? verify_address:load_address[12:1];
 wire [11:0] address_b={quadrant,character,row[2:1]};
 wire commit_word=accept && (load_wide || load_address[0]);
 wire [15:0] write_word=load_wide ? load_data:{load_data[7:0],pending_low};
 always @(posedge clk)if(accept && !load_wide && !load_address[0])pending_low<=load_data[7:0];
 genvar g;
 generate for(g=0;g<8;g=g+1)begin: plane
`ifdef SYNTHESIS
`ifdef PC1512_FONT_CYCLONE_IV
  localparam TARGET_FAMILY="Cyclone IV E";
`else
  localparam TARGET_FAMILY="Cyclone V";
`endif
  // Explicit port geometry prevents Quartus from merging the planes into a
  // wide, bank-multiplexed RAM or duplicating the two read ports.
  wire [1:0] load_q,pixel_q;
  altsyncram #(.operation_mode("BIDIR_DUAL_PORT"),.intended_device_family(TARGET_FAMILY),
   .width_a(2),.widthad_a(12),.numwords_a(4096),.width_b(2),.widthad_b(12),.numwords_b(4096),
   .width_byteena_a(1),.width_byteena_b(1),.address_reg_b("CLOCK1"),
   .outdata_reg_a("UNREGISTERED"),.outdata_reg_b("UNREGISTERED"),
   .read_during_write_mode_port_a("NEW_DATA_NO_NBE_READ"),.read_during_write_mode_port_b("NEW_DATA_NO_NBE_READ"),
   .read_during_write_mode_mixed_ports("OLD_DATA"),.power_up_uninitialized("TRUE"),
   .init_file("UNUSED"),.lpm_type("altsyncram")) ram(
   .clock0(clk),.clock1(clk),.clocken0(1'b1),.clocken1(fetch),.aclr0(1'b0),.aclr1(1'b0),
   .address_a(address_a),.address_b(address_b),.data_a({write_word[8+g],write_word[g]}),.data_b(2'b0),
   .wren_a(commit_word),.wren_b(1'b0),.rden_a(1'b1),.rden_b(1'b1),.byteena_a(1'b1),.byteena_b(1'b1),
   .q_a(load_q),.q_b(pixel_q));
`else
  (* ramstyle="M9K, no_rw_check" *) reg [1:0] cells[0:4095];
  reg [1:0] load_q,pixel_q;
  always @(posedge clk)begin
   if(commit_word)cells[address_a]<={write_word[8+g],write_word[g]};
   load_q<=cells[address_a];
  end
  always @(posedge clk)if(fetch)pixel_q<=cells[address_b];
`endif
  assign loader_q[g]=load_q[0];assign loader_q[8+g]=load_q[1];
  assign glyph_q[g]=pixel_q[0];assign glyph_q[8+g]=pixel_q[1];
 end endgenerate
 always @(posedge clk)begin
  if(reset)glyph_ready<=0;
  else if(fetch)begin glyph_lane<=row[0];glyph_ready<=ready;end
 end
 assign bits=glyph_ready ? (glyph_lane ? glyph_q[15:8]:glyph_q[7:0]):8'b0;
 assign busy=state!=IDLE;
 function automatic [31:0] crc_byte(input [31:0] c,input [7:0] d);
  reg [31:0] v;begin
   v=c^{24'b0,d};for(integer i=0;i<8;i=i+1)v=v[0] ? (v>>1)^32'hedb88320:v>>1;
   crc_byte=v;
  end
 endfunction
 wire [31:0] next_read=crc_byte(read_crc,state==CHECK_LOW ? loader_q[7:0]:verify_high);
 always @(posedge clk)begin
  if(reset)begin
   state<=IDLE;ready<=0;error<=0;bad<=0;received<=0;verify_address<=0;
   stream_crc<=32'hffffffff;read_crc<=32'hffffffff;verify_high<=0;
  end else if(load_start)begin
   state<=LOAD;ready<=0;error<=load_valid;bad<=load_valid;received<=0;
   stream_crc<=32'hffffffff;read_crc<=32'hffffffff;verify_address<=0;
  end else if(load_abort)begin
   state<=IDLE;ready<=0;error<=1;bad<=1;
  end else begin
   if(load_valid)begin
    if(!accept)begin ready<=0;error<=1;bad<=1;end
    else begin
     received<=received+{12'b0,increment};
     if(LOAD_VERIFY)stream_crc<=load_wide ? crc_byte(crc_byte(stream_crc,load_data[7:0]),load_data[15:8]):crc_byte(stream_crc,load_data[7:0]);
    end
   end
   if(load_finish)begin
    if(state==LOAD && received==14'd8192 && !bad && !load_valid)begin
     if(LOAD_VERIFY)begin state<=WAIT_READ;verify_address<=0;read_crc<=32'hffffffff;end
     else begin state<=IDLE;ready<=!error;end
    end else begin state<=IDLE;ready<=0;error<=1;bad<=1;end
   end else if(LOAD_VERIFY && state==WAIT_READ)state<=CHECK_LOW;
   else if(LOAD_VERIFY && state==CHECK_LOW)begin
    read_crc<=next_read;verify_high<=loader_q[15:8];state<=CHECK_HIGH;
   end else if(LOAD_VERIFY && state==CHECK_HIGH)begin
    read_crc<=next_read;
    if(verify_address==12'd4095)begin
     state<=IDLE;ready<=!bad && !error && next_read==stream_crc;
     if(next_read!=stream_crc)error<=1;
    end else begin verify_address<=verify_address+1'b1;state<=WAIT_READ;end
   end
  end
 end
endmodule
