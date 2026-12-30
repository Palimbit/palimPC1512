// SPDX-License-Identifier: GPL-3.0-or-later
// WIDE=1 ROS/option ROM loader with SDRAM CRC readback.
module pc1512_mister_loader(
 input wire clk,reset,initialized,ioctl_download,ioctl_wr,
 input wire [15:0] ioctl_index,ioctl_dout,input wire [26:0] ioctl_addr,
 output wire ioctl_wait,busy,output reg rom_ready,output reg hd_rom_ready,output reg error,
 output wire load_valid,load_write,input wire load_ready,
 output wire [17:0] load_address,output wire [31:0] load_wdata,output wire [3:0] load_be,
 input wire load_rsp_valid,output wire load_rsp_ready,input wire [31:0] load_rdata,
 output reg [15:0] bytes_received,output wire [31:0] rom_crc
);
 localparam IDLE=0,WRITE=1,WRITE_WAIT=2,READ=3,READ_WAIT=4,CHECK=5;
 reg [2:0] state;reg old_download,half_word,finishing,bad,loading_hd;
 reg [15:0] low_word;reg [31:0] packed_word,crc,expected_crc,verify_word;
 reg [13:0] word_index;reg [1:0] lane;reg [7:0] option_sum;
 function automatic [31:0] cb(input [31:0] c,input [7:0] d);
  reg [31:0] v;begin v=c^{24'b0,d};for(integer i=0;i<8;i=i+1)v=v[0]?(v>>1)^32'hedb88320:v>>1;cb=v;end
 endfunction
 wire valid_index=ioctl_index==0 || ioctl_index==3;
 wire [15:0] expected_bytes=loading_hd ? 16'd4096:16'd16384;
 wire [13:0] last_word=loading_hd ? 14'd1023:14'd4095;
 wire [31:0] next_crc=cb(crc,verify_word[7:0]);
 assign busy=ioctl_download || old_download || finishing || state!=IDLE;
 assign ioctl_wait=!initialized || state!=IDLE || finishing;
 assign load_valid=!reset && (state==WRITE || state==READ);
 assign load_write=state==WRITE;assign load_wdata=packed_word;assign load_be=15;
 assign load_address=loading_hd ? 18'h32000+{4'b0,word_index}:18'h3f000+{4'b0,word_index};
 assign load_rsp_ready=state==WRITE_WAIT || state==READ_WAIT;
 assign rom_crc=~expected_crc;
 always @(posedge clk)begin
  if(reset)begin
   state<=IDLE;old_download<=0;half_word<=0;finishing<=0;bad<=0;loading_hd<=0;rom_ready<=0;hd_rom_ready<=0;error<=0;
   low_word<=0;packed_word<=0;crc<=32'hffffffff;expected_crc<=0;verify_word<=0;
   word_index<=0;lane<=0;option_sum<=0;bytes_received<=0;
  end else begin
   old_download<=ioctl_download;
   if(load_valid && load_ready)state<=load_write ? WRITE_WAIT:READ_WAIT;
   if(load_rsp_valid && load_rsp_ready)begin
    if(state==WRITE_WAIT)begin state<=IDLE;word_index<=word_index+1'b1;end
    else begin verify_word<=load_rdata;lane<=0;state<=CHECK;end
   end
   if(state==CHECK)begin
    crc<=next_crc;verify_word<=verify_word>>8;lane<=lane+1'b1;
    if(lane==3)begin
     if(word_index==last_word)begin
      state<=IDLE;if(loading_hd)hd_rom_ready<=next_crc==expected_crc && !bad;else rom_ready<=next_crc==expected_crc && !bad;
      if(next_crc!=expected_crc)error<=1;
     end else begin word_index<=word_index+1'b1;state<=READ;end
    end
   end
   if(finishing && state==IDLE)begin finishing<=0;word_index<=0;crc<=32'hffffffff;state<=READ;end
   if(ioctl_download && !old_download)begin
    option_sum<=0;loading_hd<=ioctl_index==3;if(ioctl_index==3)hd_rom_ready<=0;else rom_ready<=0;bytes_received<=0;half_word<=0;crc<=32'hffffffff;word_index<=0;
    bad<=!valid_index || state!=IDLE || finishing;
    error<=!valid_index || state!=IDLE || finishing;
   end
   if(ioctl_wr)begin
    if(!ioctl_download || !old_download || (!valid_index || (ioctl_index==3)!=loading_hd) || ioctl_addr!={11'b0,bytes_received} ||
       bytes_received>=expected_bytes || state!=IDLE || finishing || bad || !initialized)begin
     bad<=1;error<=1;if(loading_hd)hd_rom_ready<=0;else rom_ready<=0;
    end else begin
     if(loading_hd)begin
      option_sum<=option_sum+ioctl_dout[7:0]+ioctl_dout[15:8];
      if((bytes_received==0 && ioctl_dout!=16'haa55) ||
         (bytes_received==2 && ioctl_dout[7:0]!=8'd8))begin bad<=1;error<=1;end
     end
     bytes_received<=bytes_received+16'd2;crc<=cb(cb(crc,ioctl_dout[7:0]),ioctl_dout[15:8]);
     half_word<=!half_word;
     if(!half_word)low_word<=ioctl_dout;
     else begin packed_word<={ioctl_dout,low_word};state<=WRITE;end
    end
   end
   if(!ioctl_download && old_download)begin
    if(bytes_received==expected_bytes && !half_word && !bad && !error && (!loading_hd || option_sum==0))begin expected_crc<=crc;finishing<=1;end
    else begin bad<=1;error<=1;if(loading_hd)hd_rom_ready<=0;else rom_ready<=0;end
   end
  end
 end
endmodule
