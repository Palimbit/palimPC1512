// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 rtzor (Palimbit). See LICENSE.
`timescale 1ns/1ps
// Glyph read path: the raster and runtime font of this tree against a
// reference pair (the same modules from an earlier commit, renamed with a
// _reference suffix by tools/test_font_path.py). Both pairs take the same
// inputs every clock: dot enable, word stream, CRTC and mode writes, font
// loads. Every output of the raster, and the RGBS the transport makes from it,
// must match on every clock with no latency allowed. The run covers 80- and
// 40-column text, 320 and 640 graphics, the 16-colour 640x200 mode, cursor,
// character blink, mode and CRTC changes in the middle of the picture, a font
// reload and gaps in the word stream.
module font_path_equivalence_tb;
 reg clk=0;always #10 clk=~clk;
 reg reset=1,vdu_reset=0;
 wire raster_reset=reset || vdu_reset;
 // Pseudo-random source shared by all stimulus.
 reg [31:0] lfsr=32'h1badb002;
 function automatic [31:0] step(input [31:0] v);step={v[30:0],v[31]^v[21]^v[1]^v[0]};endfunction
 reg [31:0] r0,r1,r2;
 always @(posedge clk)begin r0<=step(lfsr);r1<=step(step(lfsr))^32'h5bd1e995;r2<=r0*32'h9e3779b1;lfsr<=step(step(step(lfsr)));end
 // Dot enable: the core's 715909/2400000 accumulator, or a fast random one.
 reg fast_dots=0;reg [22:0] dot_phase=0;reg dot_ce=0;
 wire [22:0] dot_sum=dot_phase+23'd715909;
 always @(posedge clk)begin
  if(reset)begin dot_phase<=0;dot_ce<=0;end
  else if(fast_dots)dot_ce<=r0[1:0]!=0;
  else begin dot_ce<=dot_sum>=23'd2400000;dot_phase<=dot_sum>=23'd2400000 ? dot_sum-23'd2400000:dot_sum;end
 end
 // Video memory, as 32-bit units addressed by word_address.
 reg [31:0] memory[0:16383];
 wire [13:0] word_address;
 reg starve=0;
 wire word_valid=!starve || r1[3:0]!=0;
 // Outside the valid word the data is noise, so that only the sampled cycle can matter.
 wire [31:0] word_data=word_valid ? memory[word_address]:r2;
 reg invalidate=0;
 reg [5:0] mode_control=6'h29,colour_select=6'h00;reg [3:0] graphics_border=0;
 reg io_write=0,io_read=0;reg [15:0] io_address=0;reg [7:0] io_data=0;
 reg load_start=0,load_finish=0,load_abort=0,load_valid=0,load_wide=0;
 reg [26:0] load_address=0;reg [15:0] load_data=0;reg [1:0] quadrant=0;
 // Device under test and reference.
 wire [9:0] hpos[2];wire [8:0] vpos[2];wire [13:0] address[2],next_unit[2],line_end[2],next_line[2];
 wire unit_start[2],last_unit[2],pixel_active[2],flyback[2],underflow[2],word_miss[2],line_tick[2],frame_tick[2];
 wire height_change[2],io_valid[2];wire [7:0] io_rdata[2],character[2],bits[2];wire [2:0] row[2];wire [3:0] irgb[2];
 wire ready[2],busy[2],error[2];wire fetch;
 assign word_address=address[0];
 pc1512_raster dut(.clk(clk),.reset(raster_reset),.dot_ce(dot_ce),.invalidate(invalidate),.lightpen_pulse(1'b0),
  .height_change(height_change[0]),.mode_control(mode_control),.colour_select(colour_select),.graphics_border(graphics_border),
  .io_write(io_write),.io_read(io_read),.io_address(io_address),.io_data(io_data),.io_read_valid(io_valid[0]),.io_rdata(io_rdata[0]),
  .hpos(hpos[0]),.vpos(vpos[0]),.word_address(address[0]),.unit_start(unit_start[0]),.next_unit_address(next_unit[0]),
  .line_end_address(line_end[0]),.next_line_address(next_line[0]),.last_unit(last_unit[0]),.word_valid(word_valid),.word_data(word_data),
  .glyph_fetch(fetch),.glyph_character(character[0]),.glyph_row(row[0]),.glyph_bits(bits[0]),
  .pixel_active(pixel_active[0]),.pixel_irgb(irgb[0]),.frame_flyback(flyback[0]),.underflow(underflow[0]),.word_miss(word_miss[0]),
  .line_tick(line_tick[0]),.frame_tick(frame_tick[0]));
 pc1512_runtime_font dut_font(.clk(clk),.reset(reset),.load_start(load_start),.load_finish(load_finish),.load_abort(load_abort),
  .load_valid(load_valid),.load_wide(load_wide),.load_address(load_address),.load_data(load_data),
  .ready(ready[0]),.error(error[0]),.busy(busy[0]),.fetch(fetch),.quadrant(quadrant),.character(character[0]),.row(row[0]),.bits(bits[0]));
 pc1512_raster_reference ref_raster(.clk(clk),.reset(raster_reset),.dot_ce(dot_ce),.invalidate(invalidate),.lightpen_pulse(1'b0),
  .height_change(height_change[1]),.mode_control(mode_control),.colour_select(colour_select),.graphics_border(graphics_border),
  .io_write(io_write),.io_read(io_read),.io_address(io_address),.io_data(io_data),.io_read_valid(io_valid[1]),.io_rdata(io_rdata[1]),
  .hpos(hpos[1]),.vpos(vpos[1]),.word_address(address[1]),.unit_start(unit_start[1]),.next_unit_address(next_unit[1]),
  .line_end_address(line_end[1]),.next_line_address(next_line[1]),.last_unit(last_unit[1]),.word_valid(word_valid),.word_data(word_data),
  .glyph_character(character[1]),.glyph_row(row[1]),.glyph_bits(bits[1]),
  .pixel_active(pixel_active[1]),.pixel_irgb(irgb[1]),.frame_flyback(flyback[1]),.underflow(underflow[1]),.word_miss(word_miss[1]),
  .line_tick(line_tick[1]),.frame_tick(frame_tick[1]));
 pc1512_runtime_font_reference ref_font(.clk(clk),.reset(reset),.load_start(load_start),.load_finish(load_finish),.load_abort(load_abort),
  .load_valid(load_valid),.load_wide(load_wide),.load_address(load_address),.load_data(load_data),
  .ready(ready[1]),.error(error[1]),.busy(busy[1]),.quadrant(quadrant),.character(character[1]),.row(row[1]),.bits(bits[1]));
 // The RGBS transport and sync profile of pc1512_vdu_rgb, one per pair.
 wire sample_valid[2],hs_n[2],vs_n[2],picture[2];
 wire video_ce[2],out_hs[2],out_vs[2],out_cs[2],out_blank[2];wire [5:0] red[2],green[2],blue[2];
 reg [3:0] sample_border=0;reg sample_enabled=0;
 always @(posedge clk)if(dot_ce)begin
  sample_enabled<=mode_control[3];sample_border<=mode_control[1] && mode_control[4] ? graphics_border:colour_select[3:0];
 end
 for(genvar i=0;i<2;i++)begin: transport
  pc1512_sync profile(.clk(clk),.reset(raster_reset),.dot_ce(dot_ce),.hpos(hpos[i]),.vpos(vpos[i]),
   .sample_valid(sample_valid[i]),.hsync_n(hs_n[i]),.vsync_n(vs_n[i]),.picture(picture[i]));
  pc1512_rgb_scart rgb(.clk(clk),.reset(raster_reset),.sample_valid(sample_valid[i]),.sample_hsync_n(hs_n[i]),.sample_vsync_n(vs_n[i]),
   .sample_picture(picture[i]),.sample_blank(1'b0),.sample_enabled(sample_enabled),.pixel_active(pixel_active[i]),.pixel_irgb(irgb[i]),
   .sample_border(sample_border),.video_ce(video_ce[i]),.hsync_n(out_hs[i]),.vsync_n(out_vs[i]),.csync_n(out_cs[i]),.tv_blank(out_blank[i]),
   .red(red[i]),.green(green[i]),.blue(blue[i]));
 end
 // Cycle-for-cycle comparison of everything the pair drives.
 wire [9:0] hp0=hpos[0],hp1=hpos[1];wire [8:0] vp0=vpos[0],vp1=vpos[1];
 wire [127:0] state0={hp0,vp0,address[0],next_unit[0],line_end[0],next_line[0],unit_start[0],last_unit[0],pixel_active[0],
  flyback[0],underflow[0],word_miss[0],line_tick[0],frame_tick[0],height_change[0],io_valid[0],io_rdata[0],character[0],row[0],irgb[0],ready[0],error[0],busy[0]};
 wire [127:0] state1={hp1,vp1,address[1],next_unit[1],line_end[1],next_line[1],unit_start[1],last_unit[1],pixel_active[1],
  flyback[1],underflow[1],word_miss[1],line_tick[1],frame_tick[1],height_change[1],io_valid[1],io_rdata[1],character[1],row[1],irgb[1],ready[1],error[1],busy[1]};
 wire [31:0] video0={video_ce[0],out_hs[0],out_vs[0],out_cs[0],out_blank[0],red[0],green[0],blue[0]};
 wire [31:0] video1={video_ce[1],out_hs[1],out_vs[1],out_cs[1],out_blank[1],red[1],green[1],blue[1]};
 longint cycles=0,dots=0,frames=0;
 longint text80=0,text40=0,cga320=0,cga640=0,colour16=0,ink=0,cursor_dots=0,blink_hidden=0,mid_switches=0,starved=0,reload_dots=0;
 reg dot_d=0;
 wire text_dot=dut.area && dut.enabled && dut.ok && !dut.graphics;
 always @(posedge clk)begin
  cycles<=cycles+1;dot_d<=dot_ce && !raster_reset;
  if(frame_tick[1])frames<=frames+1;
  // The dot resolved after the glyph store.
  if(dot_d && dut.dot_glyph && !dut.dot_cursor && bits[0][dut.dot_bit])ink<=ink+1;
  if(state0!==state1)begin
   $display("state differs at cycle %0d h=%0d v=%0d: %h / %h",cycles,hp1,vp1,state0,state1);$fatal(1,"raster outputs differ");
  end
  if(video0!==video1)begin
   $display("video differs at cycle %0d h=%0d v=%0d: %h / %h",cycles,hp1,vp1,video0,video1);$fatal(1,"RGBS differs");
  end
  if(!raster_reset && dot_ce)begin
   dots<=dots+1;
   if(hp1<640 && vp1<200 && mode_control[3])begin
    if(!mode_control[1])begin
     if(mode_control[0])text80<=text80+1;else text40<=text40+1;
     if(text_dot && dut.ink_cursor)cursor_dots<=cursor_dots+1;
     if(text_dot && !dut.ink_glyph)blink_hidden<=blink_hidden+1;
    end else if(!mode_control[4])cga320<=cga320+1;
    else if(colour_select[3:0]==4'hf)colour16<=colour16+1;
    else cga640<=cga640+1;
    if(!ready[1])reload_dots<=reload_dots+1;
   end
   if(word_miss[1])starved<=starved+1;
  end
 end
 // Stimulus.
 task automatic cycle(input integer n=1);repeat(n)@(posedge clk);endtask
 task automatic crtc(input [4:0] register,input [7:0] value);
  @(posedge clk);io_write<=1;io_address<=16'h3d4;io_data<={3'b0,register};
  @(posedge clk);io_address<=16'h3d5;io_data<=value;
  @(posedge clk);io_write<=0;
 endtask
 task automatic read_back(input [4:0] register);
  @(posedge clk);io_write<=1;io_address<=16'h3d4;io_data<={3'b0,register};
  @(posedge clk);io_write<=0;io_read<=1;io_address<=16'h3d5;
  @(posedge clk);io_read<=0;
 endtask
 task automatic font_load(input [7:0] salt,input bit wide);
  @(posedge clk);load_start<=1;load_wide<=wide;
  @(posedge clk);load_start<=0;
  for(integer a=0;a<8192;a=a+(wide ? 2:1))begin
   @(posedge clk);load_valid<=1;load_address<=27'(a);
   load_data<={8'(((a+1)*37)^((a+1)>>5)^salt),8'((a*37)^(a>>5)^salt)};
   // Sparse glyph rows leave both ink and background in every cell.
   if(a%5==0)load_data[7:0]<=8'h00;
   @(posedge clk);load_valid<=0;
   if(a%97==0)cycle(r0[2:0]);
  end
  @(posedge clk);load_finish<=1;@(posedge clk);load_finish<=0;
  while(busy[0])cycle();
  if(!ready[0] || !ready[1])$fatal(1,"font not accepted");
 endtask
 // Wait until the beam reaches a line, then a random dot within it.
 task automatic wait_line(input integer line);
  while(vp1!=9'(line))cycle();
  cycle(integer'(r0[11:0]));
 endtask
 task automatic run_frames(input integer n);
  longint start;start=frames;while(frames<start+n)cycle();
 endtask
 initial begin
  for(integer i=0;i<16384;i++)begin
   memory[i]=32'(i*32'h9e3779b9)^32'(i<<7);
   // Text cells: attribute bit 7 on one cell in eight; some blank glyphs.
   if(i%8==3)memory[i][15]=1;else memory[i][15]=0;
   if(i%8==6)memory[i][31]=1;else memory[i][31]=0;
  end
  cycle(5);reset<=0;cycle(5);
  // Text during the load: the font shows as blank until it is ready.
  font_load(8'h29,1);
  crtc(10,8'h06);crtc(11,8'h07);crtc(14,8'h00);crtc(15,8'd85);
  // Fast dot enable for most of the run keeps it short; the core's rate below.
  fast_dots<=1;
  mode_control<=6'h29;colour_select<=6'h01;run_frames(2);
  // 80 columns with the cursor, through two cursor blink periods and one character blink period.
  read_back(14);read_back(15);
  run_frames(17);
  // Blink off: bit 7 selects intensity of the background.
  mode_control<=6'h09;run_frames(1);
  // 40 columns, a block cursor and a different character height.
  wait_line(120);mode_control<=6'h28;mid_switches<=mid_switches+1;
  crtc(10,8'h00);crtc(11,8'h0f);crtc(9,8'h0f);run_frames(2);crtc(9,8'h07);
  // 320x200 four-colour, both palettes and the black-and-white bit.
  wait_line(60);mode_control<=6'h2a;colour_select<=6'h12;mid_switches<=mid_switches+1;run_frames(1);
  wait_line(150);colour_select<=6'h3c;mid_switches<=mid_switches+1;run_frames(1);
  wait_line(90);mode_control<=6'h2e;mid_switches<=mid_switches+1;run_frames(1);
  // 640x200 two-colour, then the 16-colour planes.
  wait_line(30);mode_control<=6'h1a;colour_select<=6'h07;graphics_border<=4'h3;mid_switches<=mid_switches+1;run_frames(1);
  wait_line(170);colour_select<=6'h0f;mid_switches<=mid_switches+1;run_frames(2);
  // Back to text in the middle of the picture, with a start address and the cursor moved.
  wait_line(100);mode_control<=6'h29;mid_switches<=mid_switches+1;
  crtc(10,8'h05);crtc(11,8'h06);crtc(12,8'h00);crtc(13,8'h50);crtc(14,8'h00);crtc(15,8'hc8);run_frames(2);
  // Picture switched off and on, horizontal and vertical displayed zero, invalidation.
  wait_line(50);mode_control<=6'h21;cycle(4000);mode_control<=6'h29;
  wait_line(80);crtc(1,8'h00);cycle(3000);crtc(1,8'h50);
  wait_line(10);crtc(6,8'h00);cycle(3000);crtc(6,8'h19);
  wait_line(140);invalidate<=1;cycle(1);invalidate<=0;run_frames(1);
  // Gaps in the word stream, in text and graphics.
  starve<=1;run_frames(1);mode_control<=6'h1a;run_frames(1);mode_control<=6'h28;run_frames(1);starve<=0;
  // Font reload while text is shown, and the other character set quadrant.
  mode_control<=6'h29;wait_line(40);font_load(8'h96,0);run_frames(1);
  wait_line(70);quadrant<=2'd2;run_frames(1);quadrant<=0;
  // The core's own dot rate, with a mode change and a reset of the VDU mid-frame.
  fast_dots<=0;run_frames(1);
  wait_line(110);mode_control<=6'h28;mid_switches<=mid_switches+1;run_frames(1);
  wait_line(60);mode_control<=6'h2a;colour_select<=6'h30;mid_switches<=mid_switches+1;run_frames(1);
  wait_line(20);vdu_reset<=1;cycle(3);vdu_reset<=0;
  mode_control<=6'h29;crtc(10,8'h06);crtc(11,8'h07);crtc(14,8'h00);crtc(15,8'd85);run_frames(2);
  $display("cycles %0d dots %0d frames %0d",cycles,dots,frames);
  $display("active dots: text80 %0d text40 %0d cga320 %0d cga640 %0d colour16 %0d",text80,text40,cga320,cga640,colour16);
  $display("glyph ink %0d cursor %0d blink-hidden %0d mid-picture switches %0d starved units %0d dots during reload %0d",
   ink,cursor_dots,blink_hidden,mid_switches,starved,reload_dots);
  if(!text80 || !text40 || !cga320 || !cga640 || !colour16 || !ink || !cursor_dots || !blink_hidden || !starved || !reload_dots)
   $fatal(1,"a case was not exercised");
  $display("PASS glyph read path: raster, font and RGBS identical to the reference on every clock");
  $finish;
 end
endmodule
