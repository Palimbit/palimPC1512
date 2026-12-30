// SPDX-License-Identifier: GPL-3.0-or-later
// Line-buffered presentation. Four completed-line slots cross from the
// service clock to a uniform 2x pixel clock. Guest timing has no feedback.
// Only vertically blank (VS-low) lines may be repeated/skipped for rate drift.
// Each stored line is sent twice at the full pixel clock (31 kHz), or, while
// single_request is set, once with a pixel every second clock (15 kHz). Every
// pixel on the outputs lasts the same number of pixel clocks.
// Vertical sync lasts 16 lines at 15 kHz, as the VDU's, and 2 lines at 31 kHz.
// composite_request puts composite sync on hs_out: the exclusive OR of the
// active-low horizontal and vertical syncs, as the VDU's composite output.
// STORE_DE: a display-enable bit is stored with each pixel.
//
// Depth. A stored line (L) lasts H_TOTAL dots at the input and 2*H_TOTAL
// pixel clocks at the output; with the pixel clock at twice the dot rate
// both sides move one line per L. A line is published when it is complete.
// Let D be the time from a line's publication to the start of its reading.
// Reading may start only once the line is published (D > 0). The writer
// begins line j+1 in the slot of line j-3, which the reader leaves when it
// starts line j-2, so D < 2L. Both bounds also lose the two-register
// pointer synchronisers, a few clocks. The reader keeps D away from both
// bounds with decisions taken from the fill level part-way through a line:
// - it starts reading at a line boundary only if the line was already
//   published half a line before it, so D starts in [L/2,3L/2);
// - on a blank line it repeats the line if the next one was not yet
//   published a quarter of a line before the boundary (D < L/4): D grows
//   by L;
// - on a blank line it skips the next blank line if the one after it was
//   already published half a line before the boundary (D >= 3L/2): D
//   shrinks by L.
// A repeat leaves D below 5L/4 and a skip leaves it above L/2, so neither
// triggers the other. D therefore stays within [L/4,3L/2] up to the drift
// of one field between blank lines: the margin is at least L/4 on each
// side, so the two rates may differ by up to about L/4 per field (about
// 0.09 % at 262 lines).
module pc1512_video_uniform #(
 parameter integer H_TOTAL=912,H_SYNC_WIDTH=80,
 parameter bit STORE_DE=0
)(
 input wire clk,pixel_clk,reset,single_request,composite_request,
 /* verilator lint_off UNUSEDSIGNAL */ input wire de_in, /* verilator lint_on UNUSEDSIGNAL */
 input wire ce_in,hs_in,vs_in,
 input wire [5:0] r_in,g_in,b_in,
 output wire hs_out,vs_out,de_out,ce_out,
 output wire [5:0] red,green,blue,
 output reg overflow,underflow,
 output reg [31:0] blank_repeats,blank_skips
);
 (* ASYNC_REG="TRUE" *) reg [1:0] write_reset_pipe,read_reset_pipe;
 always @(posedge clk or posedge reset)if(reset)write_reset_pipe<=3;else write_reset_pipe<={write_reset_pipe[0],1'b0};
 always @(posedge pixel_clk or posedge reset)if(reset)read_reset_pipe<=3;else read_reset_pipe<={read_reset_pipe[0],1'b0};
 wire write_reset=write_reset_pipe[1],read_reset=read_reset_pipe[1];
 localparam integer WIDTH=STORE_DE ? 19:18;
 wire [WIDTH-1:0] write_word;
 generate if(STORE_DE)begin:with_de assign write_word={de_in,r_in,g_in,b_in};end
 else begin:without_de assign write_word={r_in,g_in,b_in};end endgenerate
 (* ramstyle="M9K" *) reg [WIDTH-1:0] lines[0:4095];
 reg [3:0] tags;
 reg [2:0] wr_binary,wr_gray,rd_binary,rd_gray;
 (* ASYNC_REG="TRUE" *) reg [2:0] rd_meta,rd_sync,wr_meta,wr_sync;
 reg last_hs,capturing,write_vs;
 reg [9:0] write_pos;
 wire start_line=ce_in && last_hs && !hs_in;
 wire publish=start_line && capturing && write_pos==10'(H_TOTAL);
 wire [2:0] after_write=wr_binary+{2'b0,publish};
 wire [2:0] after_gray=(after_write>>1)^after_write;
 wire full_after=after_gray=={~rd_sync[2:1],rd_sync[0]};
 wire [11:0] wa=start_line ? {after_write[1:0],10'b0}:{wr_binary[1:0],write_pos};
 always @(posedge clk)begin
  if(ce_in && !write_reset && (start_line ? !full_after:capturing))lines[wa]<=write_word;
 end
 always @(posedge clk)begin
  if(write_reset)begin
   wr_binary<=0;wr_gray<=0;rd_meta<=0;rd_sync<=0;tags<=4'hf;
   last_hs<=1;capturing<=0;write_pos<=0;write_vs<=1;overflow<=0;
  end else begin
   rd_meta<=rd_gray;rd_sync<=rd_meta;
   if(ce_in)begin
    last_hs<=hs_in;
    if(start_line)begin
     if(publish)begin tags[wr_binary[1:0]]<=write_vs;wr_binary<=after_write;wr_gray<=after_gray;end
     capturing<=!full_after;write_pos<=1;write_vs<=vs_in;
     if(full_after && vs_in)overflow<=1;
    end else if(capturing)write_pos<=write_pos+1'b1;
   end
  end
 end
 function automatic [2:0] binary(input [2:0] gray);
  begin binary[2]=gray[2];for(integer i=1;i>=0;i=i-1)binary[i]=binary[i+1]^gray[i];end
 endfunction
 // Published lines from the one being read (or, between readings, the next
 // one to read) onwards.
 wire [2:0] level=binary(wr_sync)-rd_binary;
 reg skip_pending;
 wire [1:0] following=rd_binary[1:0]+2'd1;
 wire [1:0] read_bank=skip_pending ? following:rd_binary[1:0];
 wire head_vs=tags[read_bank];
 // Fill level samples: half a line (mid_*) and a quarter of a line
 // (late_short) before the line boundary at which they are used.
 reg mid_ready,mid_ahead,late_short;
 wire can_repeat=!head_vs && late_short;
 wire can_skip=!head_vs && mid_ahead && !tags[following];
 // Even a blank-line skip advances Gray ownership by one slot per clock.
 wire [2:0] consumed=can_repeat ? 3'd0:3'd1;
 wire [2:0] next_read=rd_binary+consumed;
 reg [9:0] x;
 reg [9:0] fallback_y;
 reg copy_number,reading,last_source_vs;
 reg [4:0] vs_lines;
 reg [WIDTH-1:0] line_q;reg [17:0] rgb;
 reg active_q,hs_q,vs_q,video_hs,video_vs,video_de;
 // Line rate and sync form: change only between stored lines. The requests
 // cross from the service clock through two registers each.
 (* ASYNC_REG="TRUE" *) reg single_meta,single_sync,composite_meta,composite_sync;
 reg single,half,composite;
 wire step=!single || half;
 reg [2:0] step_delay;
 wire vs_edge=reading && x==0 && !copy_number && !head_vs && last_source_vs;
 // A stored line ends with the only copy (15 kHz) or the second (31 kHz).
 // The copy number also alternates between readings, so that the sample
 // points keep their place in the line.
 wire line_end=x==10'(H_TOTAL-1);
 wire line_boundary=line_end && (single || copy_number);
 wire at_mid=single ? x==10'(H_TOTAL/2-1):line_end && !copy_number;
 wire at_late=single ? x==10'(H_TOTAL*3/4-1):x==10'(H_TOTAL/2-1) && copy_number;
 // The dual-port memory has no reset. Committed bank pointers, synchronized
 // through Gray code, are the ownership token; never read a bank being filled.
 always @(posedge pixel_clk)if(!read_reset && reading)line_q<=lines[{read_bank,x}];
 always @(posedge pixel_clk)begin
  if(read_reset)begin
   rd_binary<=0;rd_gray<=0;wr_meta<=0;wr_sync<=0;skip_pending<=0;
   x<=0;fallback_y<=0;copy_number<=0;reading<=0;last_source_vs<=1;vs_lines<=0;
   mid_ready<=0;mid_ahead<=0;late_short<=0;
   active_q<=0;hs_q<=1;vs_q<=1;video_hs<=1;video_vs<=1;video_de<=0;rgb<=0;
   single_meta<=0;single_sync<=0;single<=0;half<=0;step_delay<=0;
   composite_meta<=0;composite_sync<=0;composite<=0;
   underflow<=0;blank_repeats<=0;blank_skips<=0;
  end else begin
   wr_meta<=wr_gray;wr_sync<=wr_meta;
   single_meta<=single_request;single_sync<=single_meta;
   composite_meta<=composite_request;composite_sync<=composite_meta;
   half<=single && !half;step_delay<={step_delay[1:0],step};
   if(skip_pending)begin
    rd_binary<=rd_binary+3'd1;rd_gray<=((rd_binary+3'd1)>>1)^(rd_binary+3'd1);skip_pending<=0;
   end
   hs_q<=x>=10'(H_SYNC_WIDTH);
   vs_q<=reading ? !(vs_edge || vs_lines!=0):!(fallback_y>=448 && fallback_y<450);
   active_q<=reading;rgb<=active_q ? line_q[17:0]:18'b0;video_vs<=vs_q;
   video_hs<=composite ? !(hs_q ^ vs_q):hs_q;
   video_de<=active_q && (STORE_DE ? line_q[WIDTH-1]:1'b1);
   if(step)begin
   if(vs_edge)vs_lines<=single ? 5'd16:5'd2;
   if(reading && x==0 && !copy_number)last_source_vs<=head_vs;
   if(at_mid)begin mid_ready<=level!=0;mid_ahead<=level>=3;end
   if(at_late)late_short<=level<=1;
   if(line_end)begin
    x<=0;
    // The free-running raster without a source keeps 262 lines per field.
    fallback_y<=fallback_y>=(single ? 10'd522:10'd523) ? 10'd0:fallback_y+(single ? 10'd2:10'd1);
    if(vs_lines!=0)vs_lines<=vs_lines-1'b1;
    if(!line_boundary)copy_number<=1;
    else begin
     copy_number<=0;single<=single_sync;composite<=composite_sync;
     if(!reading)reading<=mid_ready;
     else begin
      // A line not yet published stops the reading; its slot stays with
      // the writer and reading resumes with it.
      rd_binary<=next_read;rd_gray<=(next_read>>1)^next_read;
      if(level<=1 && !can_repeat)begin underflow<=1;reading<=0;end
      if(can_repeat)blank_repeats<=blank_repeats+1'b1;
      if(can_skip)begin blank_skips<=blank_skips+1'b1;skip_pending<=1;end
     end
    end
   end else x<=x+1'b1;
   end
  end
 end
 assign hs_out=video_hs;
 assign vs_out=video_vs;
 assign de_out=video_de;
 // One pixel per enable, aligned with the registered RGB and syncs.
 assign ce_out=step_delay[2];
 assign {red,green,blue}=rgb;
`ifndef SYNTHESIS
 reg [3:0] previous_wr,previous_rd;
 always @(posedge clk)begin
  if(write_reset)previous_wr<=0;
  else begin
   if(!$onehot0(previous_wr^wr_gray))$fatal(1,"write Gray pointer changed multiple bits");
   previous_wr<=wr_gray;
   if(ce_in && (start_line ? !full_after:capturing) && reading && wa[11:10]==read_bank)
    $fatal(1,"uniform output read/write bank ownership collision");
  end
 end
 always @(posedge pixel_clk)begin
  if(read_reset)previous_rd<=0;
  else begin
   if(!$onehot0(previous_rd^rd_gray))$fatal(1,"read Gray pointer changed multiple bits");
   previous_rd<=rd_gray;
  end
 end
`endif
endmodule
