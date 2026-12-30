// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 rtzor (Palimbit). See LICENSE.
`timescale 1ps/1ps
// SiDi video output: a synthetic 912x262 VDU raster at the 48 MHz service
// clock (dot enable 715909/2400000) into two line buffers wired as the SiDi
// top wires them, one with separate sync and one with composite sync. At
// 15 kHz and 31 kHz, check the pixel width, the line and frame period, the
// sync widths, the picture, and that composite sync is the exclusive OR of
// the separate syncs. Two more buffers run from pixel clocks 0.05 % faster
// and 0.05 % slower, so that the reader has to repeat and skip blank lines;
// no buffer may lose a line or run out of them.
module pc1512_sidi_video_tb;
 reg clk=0,pixel_clk=0,reset=1;
 always #10417 clk=~clk;             // 48 MHz
 always #17460 pixel_clk=~pixel_clk;  // 28.636 MHz
 reg fast_clk=0,slow_clk=0;
 always #17451 fast_clk=~fast_clk;
 always #17469 slow_clk=~slow_clk;
 reg tv_mode=1;
 // Source: dot enable, 912 dots x 262 lines, 640x200 picture, active-low
 // syncs at the VDU's positions (HS dots 720-799, VS lines 224-239).
 reg [22:0] phase=0;reg dot=0;
 reg [9:0] hpos=0;reg [8:0] vpos=0;
 reg ce_in=0,hs_in=1,vs_in=1;reg [5:0] r_in=0,g_in=0,b_in=0;
 always @(posedge clk)begin
  dot<=phase+23'd715909>=23'd2400000;
  phase<=phase+23'd715909>=23'd2400000 ? phase+23'd715909-23'd2400000:phase+23'd715909;
  ce_in<=dot;
  if(dot)begin
   hpos<=hpos==911 ? 10'd0:hpos+1'b1;
   if(hpos==911)vpos<=vpos==261 ? 9'd0:vpos+1'b1;
   hs_in<=!(hpos>=720 && hpos<800);vs_in<=!(vpos>=224 && vpos<240);
   // Inside the picture every dot differs from its neighbours and none is 0.
   if(hpos<640 && vpos<200)begin r_in<={hpos[4:0],1'b1};g_in<={vpos[5:0]};b_in<={hpos[9:5],1'b1};end
   else begin r_in<=0;g_in<=0;b_in<=0;end
  end
 end
 wire s_hs,s_vs,c_hs,c_vs;wire [5:0] s_r,s_g,s_b,c_r,c_g,c_b;
 wire [3:0] overflow,underflow;wire [31:0] repeats[0:3],skips[0:3];
 pc1512_video_uniform separate(.clk(clk),.pixel_clk(pixel_clk),.reset(reset),
  .single_request(tv_mode),.composite_request(1'b0),.de_in(1'b0),
  .ce_in(ce_in),.hs_in(hs_in),.vs_in(vs_in),.r_in(r_in),.g_in(g_in),.b_in(b_in),
  .overflow(overflow[0]),.underflow(underflow[0]),.blank_repeats(repeats[0]),.blank_skips(skips[0]),.de_out(),.ce_out(),
  .hs_out(s_hs),.vs_out(s_vs),.red(s_r),.green(s_g),.blue(s_b));
 pc1512_video_uniform composite(.clk(clk),.pixel_clk(pixel_clk),.reset(reset),
  .single_request(tv_mode),.composite_request(tv_mode),.de_in(1'b0),
  .ce_in(ce_in),.hs_in(hs_in),.vs_in(vs_in),.r_in(r_in),.g_in(g_in),.b_in(b_in),
  .overflow(overflow[1]),.underflow(underflow[1]),.blank_repeats(repeats[1]),.blank_skips(skips[1]),.de_out(),.ce_out(),
  .hs_out(c_hs),.vs_out(c_vs),.red(c_r),.green(c_g),.blue(c_b));
 pc1512_video_uniform fast(.clk(clk),.pixel_clk(fast_clk),.reset(reset),
  .single_request(tv_mode),.composite_request(1'b0),.de_in(1'b0),
  .ce_in(ce_in),.hs_in(hs_in),.vs_in(vs_in),.r_in(r_in),.g_in(g_in),.b_in(b_in),
  .overflow(overflow[2]),.underflow(underflow[2]),.blank_repeats(repeats[2]),.blank_skips(skips[2]),.de_out(),.ce_out(),
  .hs_out(),.vs_out(),.red(),.green(),.blue());
 pc1512_video_uniform slow(.clk(clk),.pixel_clk(slow_clk),.reset(reset),
  .single_request(tv_mode),.composite_request(1'b0),.de_in(1'b0),
  .ce_in(ce_in),.hs_in(hs_in),.vs_in(vs_in),.r_in(r_in),.g_in(g_in),.b_in(b_in),
  .overflow(overflow[3]),.underflow(underflow[3]),.blank_repeats(repeats[3]),.blank_skips(skips[3]),.de_out(),.ce_out(),
  .hs_out(),.vs_out(),.red(),.green(),.blue());
 // Output monitor, pixel clock domain. Syncs are active low.
 integer t=0,last_hs=-1,last_vs=-1,hs_start=0,vs_start=0,line_period=0,hs_width=0,vs_width=0,frame_period=0;
 integer run=0,bad_runs=0,runs=0,line_pixels=0,pixels_per_line=0,picture_lines=0,lines_at_vs=0,frames=0;
 integer sync_errors=0,serrations=0;
 reg prev_hs=1,prev_vs=1,prev_c_hs=1,checking=0;reg [17:0] prev_rgb=0;
 wire [17:0] rgb={s_r,s_g,s_b};
 integer pixel_clocks;
 always @(posedge pixel_clk)begin
  t<=t+1;prev_hs<=s_hs;prev_vs<=s_vs;prev_c_hs<=c_hs;prev_rgb<=rgb;
  if(!s_hs && prev_hs)begin
   if(last_hs>=0)line_period<=t-last_hs;
   last_hs<=t;hs_start<=t;
  end
  if(s_hs && !prev_hs)hs_width<=t-hs_start;
  if(!s_vs && prev_vs)begin
   if(last_vs>=0)frame_period<=t-last_vs;
   last_vs<=t;vs_start<=t;frames<=frames+1;lines_at_vs<=picture_lines;picture_lines<=0;
  end
  if(s_vs && !prev_vs)vs_width<=t-vs_start;
  // Pixel runs: every picture pixel lasts the same number of clocks.
  if(rgb!=prev_rgb)begin
   if(prev_rgb!=0)begin
    runs<=runs+1;
    if(checking && run!=pixel_clocks)begin
     if(bad_runs<8)$display("pixel %05x lasts %0d clocks",prev_rgb,run);bad_runs<=bad_runs+1;end
   end
   run<=1;
  end else run<=run+1;
  if(rgb!=0 && prev_rgb==0)line_pixels<=1;
  else if(rgb!=0 && rgb!=prev_rgb)line_pixels<=line_pixels+1;
  else if(rgb==0 && prev_rgb!=0)begin pixels_per_line<=line_pixels;picture_lines<=picture_lines+1;end
  // Composite sync (15 kHz only) against the separate syncs of the twin buffer.
  if(checking && tv_mode)begin
   if(c_hs!==!(s_hs^s_vs) || c_vs!==s_vs || {c_r,c_g,c_b}!==rgb)begin
    if(sync_errors<8)$display("composite output differs at clock %0d",t);sync_errors<=sync_errors+1;end
   if(!s_vs && !c_hs && prev_c_hs)serrations<=serrations+1;
  end
 end
 task automatic wait_frames(input integer n);
  integer target;begin target=frames+n;while(frames<target)@(posedge pixel_clk);end
 endtask
 task automatic check_mode(input single,input string name);
  integer line_clocks,first_serration;
  begin
   tv_mode=single;pixel_clocks=single ? 2:1;line_clocks=single ? 1824:912;
   checking=0;wait_frames(3);first_serration=serrations;
   checking=1;bad_runs=0;sync_errors=0;wait_frames(2);checking=0;
   $display("%s: line=%0d clocks hs=%0d vs=%0d frame=%0d picture lines=%0d pixels/line=%0d composite serrations=%0d",
    name,line_period,hs_width,vs_width,frame_period,lines_at_vs,pixels_per_line,serrations-first_serration);
   if(line_period!=line_clocks)$fatal(1,"%s: line period %0d",name,line_period);
   if(hs_width!=80*pixel_clocks)$fatal(1,"%s: HS width %0d",name,hs_width);
   if(vs_width!=(single ? 16:2)*line_clocks)$fatal(1,"%s: VS width %0d",name,vs_width);
   if(frame_period<477888-1824 || frame_period>477888+1824)$fatal(1,"%s: frame period %0d",name,frame_period);
   if(lines_at_vs!=(single ? 200:400))$fatal(1,"%s: %0d picture lines",name,lines_at_vs);
   if(pixels_per_line!=640)$fatal(1,"%s: %0d pixels per line",name,pixels_per_line);
   if(bad_runs!=0)$fatal(1,"%s: %0d pixels of uneven width",name,bad_runs);
   if(sync_errors!=0)$fatal(1,"%s: composite sync differs %0d times",name,sync_errors);
   // Two frames of 16 serrated vertical sync lines each.
   if(single && serrations-first_serration!=2*16)$fatal(1,"%s: %0d serrations",name,serrations-first_serration);
  end
 endtask
 initial begin
  repeat(20)@(posedge clk);reset=0;
  check_mode(1,"15 kHz");
  check_mode(0,"31 kHz");
  check_mode(1,"15 kHz again");
  for(integer i=0;i<4;i=i+1)$display("buffer %0d: blank repeats %0d skips %0d overflow %0d underflow %0d",i,repeats[i],skips[i],overflow[i],underflow[i]);
  if(overflow!=0 || underflow!=0)$fatal(1,"a line buffer lost a line or ran out of lines");
  if(repeats[2]==0 || skips[3]==0)$fatal(1,"the drifting buffers did not correct");
  $display("PASS: SiDi 15/31 kHz through the line buffer, pixel width, line/frame timing, syncs and composite sync");
  $finish;
 end
 initial begin #2000000000000;$fatal(1,"timeout");end
endmodule
