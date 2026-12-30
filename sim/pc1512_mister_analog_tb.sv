// SPDX-License-Identifier: GPL-3.0-or-later
`timescale 1ps/1ps
// MiSTer video output: a synthetic 912x262 VDU raster at the 48 MHz service
// clock (dot enable 715909/2400000) into pc1512_mister_analog. For each value
// of forced_scandoubler, check the line and frame period, sync widths, pixel enable, display enable and the picture.
module pc1512_mister_analog_tb;
 reg clk=0,pixel_clk=0,reset=1;
 always #10417 clk=~clk;             // 48 MHz
 always #17460 pixel_clk=~pixel_clk;  // 28.636 MHz
 reg forced=0;
 // Source: dot enable, 912 dots x 262 lines, 640x200 picture.
 reg [22:0] phase=0;reg dot=0;
 reg [9:0] hpos=0;reg [8:0] vpos=0;
 reg ce_in=0,hs_in=0,vs_in=0,de_in=0;reg [7:0] r_in=0,g_in=0,b_in=0;
 always @(posedge clk)begin
  dot<=phase+23'd715909>=23'd2400000;
  phase<=phase+23'd715909>=23'd2400000 ? phase+23'd715909-23'd2400000:phase+23'd715909;
  ce_in<=dot;
  if(dot)begin
   hpos<=hpos==911 ? 10'd0:hpos+1'b1;
   if(hpos==911)vpos<=vpos==261 ? 9'd0:vpos+1'b1;
   hs_in<=hpos>=736 && hpos<816;vs_in<=vpos>=224 && vpos<227;de_in<=hpos<640 && vpos<200;
   r_in<={hpos[5:0],2'b0};g_in<={vpos[5:0],2'b0};b_in<={hpos[9:6],vpos[7:6],2'b0};
  end
 end
 wire ce,hs,vs,de,line_double;wire [7:0] red,green,blue;
 pc1512_mister_analog dut(.clk(clk),.pixel_clk(pixel_clk),.reset(reset),.forced_scandoubler(forced),
  .ce_in(ce_in),.hs_in(hs_in),.vs_in(vs_in),.de_in(de_in),.red_in(r_in),.green_in(g_in),.blue_in(b_in),
  .ce(ce),.hs(hs),.vs(vs),.de(de),.red(red),.green(green),.blue(blue),.line_double(line_double));
 // Output monitor, pixel clock domain.
 integer t=0,last_hs=-1,last_vs=-1,hs_start=0,line_period=0,hs_width=0,frame_period=0;
 integer de_pixels=0,line_pixels=0,picture_lines=0,frame_lines=0,errors=0,frames=0,ce_highs=0,ce_lows=0,ce_pairs=0;
 integer y_now=-1,y_prev=-1,y_repeat=0,line_y=-1;
 reg prev_hs=0,prev_vs=0,prev_de=0,prev_ce=0,checking=0;
 wire [9:0] x_out={blue[7:4],red[7:2]};wire [7:0] y_out={blue[3:2],green[7:2]};
 always @(posedge pixel_clk)begin
  t<=t+1;prev_hs<=hs;prev_vs<=vs;prev_ce<=ce;
  if(ce)ce_highs<=ce_highs+1;else ce_lows<=ce_lows+1;
  if(ce && prev_ce)ce_pairs<=ce_pairs+1;
  if(hs && !prev_hs)begin
   if(last_hs>=0)line_period<=t-last_hs;
   last_hs<=t;hs_start<=t;frame_lines<=frame_lines+1;
  end
  if(!hs && prev_hs)hs_width<=t-hs_start;
  if(vs && !prev_vs)begin
   if(last_vs>=0)frame_period<=t-last_vs;
   last_vs<=t;frames<=frames+1;frame_lines<=0;picture_lines<=0;y_prev<=-1;y_repeat<=0;
  end
  if(ce)begin
   prev_de<=de;
   if(de)begin
    if(!prev_de)begin line_pixels<=1;line_y<=y_out;if(checking && x_out!=0)begin errors<=errors+1;$display("line starts at x=%0d",x_out);end end
    else begin
     line_pixels<=line_pixels+1;
     if(checking && (x_out!=10'(line_pixels) || y_out!=8'(line_y)))begin
      if(errors<8)$display("pixel %0d of line %0d reads x=%0d y=%0d",line_pixels,line_y,x_out,y_out);errors<=errors+1;end
    end
   end else if(prev_de)begin
    // End of a picture line.
    picture_lines<=picture_lines+1;de_pixels<=line_pixels;
    if(checking && line_pixels!=640)begin errors<=errors+1;$display("line %0d has %0d pixels",line_y,line_pixels);end
    if(checking && y_prev>=0)begin
     if(line_double ? !(line_y==y_prev && y_repeat==0 || line_y==y_prev+1 && y_repeat==1):line_y!=y_prev+1)begin
      errors<=errors+1;$display("line order %0d after %0d (double=%0d)",line_y,y_prev,line_double);end
    end
    y_repeat<=line_y==y_prev ? 1:0;y_prev<=line_y;
   end
  end
 end
 task automatic wait_frames(input integer n);
  integer target;begin target=frames+n;while(frames<target)@(posedge pixel_clk);end
 endtask
 integer pl_at_vs;
 always @(posedge pixel_clk)if(vs && !prev_vs)pl_at_vs<=picture_lines;
 task automatic check_mode(input f,input expect_double,input string name);
  integer highs,lows,pairs;
  begin
   forced=f;checking=0;wait_frames(3);
   checking=1;highs=ce_highs;lows=ce_lows;pairs=ce_pairs;wait_frames(2);checking=0;
   highs=ce_highs-highs;lows=ce_lows-lows;pairs=ce_pairs-pairs;
   $display("%s: double=%0d line=%0d clocks hs=%0d frame=%0d clocks picture lines=%0d pixels/line=%0d ce high/low=%0d/%0d",
    name,line_double,line_period,hs_width,frame_period,pl_at_vs,de_pixels,highs,lows);
   if(line_double!==expect_double)$fatal(1,"%s: wrong line rate selected",name);
   if(line_period!=(expect_double ? 912:1824))$fatal(1,"%s: line period %0d",name,line_period);
   if(hs_width!=(expect_double ? 80:160))$fatal(1,"%s: HS width %0d",name,hs_width);
   if(frame_period<477888-1824 || frame_period>477888+1824)$fatal(1,"%s: frame period %0d",name,frame_period);
   if(pl_at_vs!=(expect_double ? 400:200))$fatal(1,"%s: %0d picture lines",name,pl_at_vs);
   if(de_pixels!=640)$fatal(1,"%s: %0d pixels per line",name,de_pixels);
   if(expect_double ? lows!=0:(pairs!=0 || highs<lows-1 || highs>lows+1))$fatal(1,"%s: pixel enable pattern",name);
   if(errors!=0)$fatal(1,"%s: %0d picture errors",name,errors);
  end
 endtask
 initial begin
  repeat(20)@(posedge clk);reset=0;
  check_mode(0,0,"no forced_scandoubler, 15.7 kHz");
  check_mode(1,1,"forced_scandoubler, 31.5 kHz");
  check_mode(0,0,"forced_scandoubler cleared, 15.7 kHz");
  check_mode(1,1,"forced_scandoubler set again, 31.5 kHz");
  $display("PASS: line rate from forced_scandoubler, line/frame timing, pixel enable, display enable and picture");
  $finish;
 end
 initial begin #2000000000000;$fatal(1,"timeout");end
endmodule
