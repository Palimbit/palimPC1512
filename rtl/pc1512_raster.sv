// SPDX-License-Identifier: GPL-3.0-or-later
`timescale 1ns/1ps
// Pixel/address stage. dot_ce is an external high-resolution dot enable.
// 912 dots/262 lines are an explicit nominal profile, not recovered 40041 logic.
// No sync pins, guest bus timing or atomic SDRAM capture here.
module pc1512_raster #(
    parameter integer H_TOTAL=912,V_TOTAL=262
)(
    input wire clk,reset,dot_ce,invalidate,
    input wire lightpen_pulse,
    output wire height_change,
    input wire [5:0] mode_control,colour_select,input wire [3:0] graphics_border,
    /* verilator lint_off UNUSEDSIGNAL */ input wire io_write,io_read,input wire [15:0] io_address,input wire [7:0] io_data, /* verilator lint_on UNUSEDSIGNAL */
    output reg io_read_valid,output reg [7:0] io_rdata,
    output reg [9:0] hpos,output reg [8:0] vpos,
    output wire [13:0] word_address,output wire unit_start,
    output wire [13:0] next_unit_address,line_end_address,next_line_address,
    output wire last_unit,
    input wire word_valid,input wire [31:0] word_data,
    output wire glyph_fetch,output wire [7:0] glyph_character,output wire [2:0] glyph_row,
    input wire [7:0] glyph_bits,
    output reg pixel_active,output wire [3:0] pixel_irgb,
    output wire frame_flyback,output reg underflow,output wire word_miss,
    output reg line_tick,frame_tick
);
    // Deterministic power-up value and retention across VDU reset are FPGA policy.
    // TR1 gives M+1/2 (graphics,40col), M+3/4 (80col), not the 40041 phase.
    // Choose the lower offset at the synchronized event; no calibrated optical delay.
    reg [13:0] lightpen_address=0;
    reg [4:0] selected,max_raster,cursor_start,cursor_end;
    /* verilator lint_off UNUSEDSIGNAL */ reg horizontal_on,vertical_on;reg [13:0] start_address,cursor_address; /* verilator lint_on UNUSEDSIGNAL */
    reg [12:0] row_address;reg [4:0] raster_line;reg [4:0] frame_count;
    assign height_change=io_write && io_address[9:3]==7'h7a && io_address[0] &&
        selected==9 && io_data[4:0]!=max_raster;
    reg [31:0] held_word;reg [7:0] held_attribute;
    reg held_ok,held_cursor;
    wire graphics=mode_control[1],g2=graphics && mode_control[4];
    wire alpha80=mode_control[0];
    wire area=hpos<640 && vpos<200;
    wire enabled=mode_control[3] && horizontal_on && vertical_on;
    wire [6:0] column=graphics ? {1'b0,hpos[9:4]} : alpha80 ? hpos[9:3] : {1'b0,hpos[9:4]};
    wire [12:0] character_address=row_address+{6'b0,column};
    wire [13:0] pen_candidate={1'b0,character_address}+
        (!graphics && alpha80 ? 14'd3 : 14'd1);
    always @(posedge clk) begin
        if(!reset && lightpen_pulse)
            lightpen_address<=pen_candidate & (graphics ? 14'h0fff : 14'h1fff);
    end
    // Graphics CRTC addresses name pairs, within a 4KiB range. RA0 picks
    // the 8KiB bank; hpos[3] selects the second byte of each pair.
    wire [11:0] graphics_pair=character_address[11:0];
    assign word_address=graphics ? {raster_line[0],graphics_pair,hpos[3]} :
                                  {2'b0,character_address[12:1]};
    assign unit_start=area && (graphics ? hpos[2:0]==0 :
                                        alpha80 ? hpos[2:0]==0 : hpos[3:0]==0);
    wire [12:0] end_character=row_address+(graphics || !alpha80 ? 13'd39 : 13'd79);
    wire [12:0] next_row=32'(vpos)==V_TOTAL-1 ? start_address[12:0] :
        raster_line==max_raster ? row_address+(graphics || !alpha80 ? 13'd40 : 13'd80) : row_address;
    /* verilator lint_off UNUSEDSIGNAL */ wire [4:0] next_ra=(32'(vpos)==V_TOTAL-1 || raster_line==max_raster) ? 5'd0 : raster_line+5'd1; /* verilator lint_on UNUSEDSIGNAL */
    /* verilator lint_off UNUSEDSIGNAL */ wire [12:0] following_character=character_address+13'd1; /* verilator lint_on UNUSEDSIGNAL */
    assign last_unit=area && hpos==(graphics || alpha80 ? 10'd632 : 10'd624);
    assign line_end_address=graphics ? {raster_line[0],end_character[11:0],1'b1} :
                                             {2'b0,end_character[12:1]};
    assign next_line_address=graphics ? {next_ra[0],next_row[11:0],1'b0} : {2'b0,next_row[12:1]};
    assign next_unit_address=last_unit ? next_line_address : graphics ?
        {word_address[13],word_address[12:0]+13'd1} : {2'b0,following_character[12:1]};
    wire [15:0] character_pair=character_address[0] ? word_data[31:16] : word_data[15:0];
    assign glyph_character=character_pair[7:0];
    assign glyph_row=raster_line[2:0];
    // The glyph store takes its address at the dot that starts a character and
    // holds that glyph on glyph_bits for the rest of the character.
    assign glyph_fetch=!reset && dot_ce && unit_start;
    assign frame_flyback=vpos>=200 && vpos<246;
    assign word_miss=!reset && dot_ce && unit_start && enabled && !word_valid;
    wire cursor_now=character_address==cursor_address[12:0] &&
                    cursor_start!=31 && raster_line>=cursor_start &&
                    raster_line<=cursor_end && !frame_count[3];
    reg [31:0] pixels;reg [7:0] attribute;reg ok,cursor;
    reg [7:0] intensity_pixels,red_pixels,green_pixels,blue_pixels;
    wire [2:0] pair_shift={~hpos[2:1],1'b0};
    reg [3:0] colour,border_colour;reg [1:0] pair;
    // A text dot is resolved after the glyph store: ink takes the foreground,
    // otherwise the dot keeps the colour registered with it.
    reg ink_cursor,ink_glyph;reg [2:0] ink_bit;
    reg [3:0] dot_colour,dot_foreground;reg dot_cursor,dot_glyph;reg [2:0] dot_bit;
    assign pixel_irgb=dot_cursor || (dot_glyph && glyph_bits[dot_bit]) ? dot_foreground : dot_colour;
    /* verilator lint_off UNUSEDSIGNAL */ integer bit_index; /* verilator lint_on UNUSEDSIGNAL */
    always @* begin
        io_read_valid=0;io_rdata=0;
        if(io_read && io_address[9:3]==7'h7a && io_address[0]) begin
            case(selected)
                14:begin io_read_valid=1;io_rdata={2'b0,cursor_address[13:8]};end
                15:begin io_read_valid=1;io_rdata=cursor_address[7:0];end
                16:begin io_read_valid=1;io_rdata={2'b0,lightpen_address[13:8]};end
                17:begin io_read_valid=1;io_rdata=lightpen_address[7:0];end
                default:begin end
            endcase
        end
        pixels=unit_start ? word_data : held_word;
        intensity_pixels=pixels[7:0];red_pixels=pixels[15:8];
        green_pixels=pixels[23:16];blue_pixels=pixels[31:24];
        attribute=unit_start ? character_pair[15:8] : held_attribute;
        ok=!invalidate && (unit_start ? word_valid : held_ok);
        cursor=unit_start ? cursor_now : held_cursor;
        border_colour=g2 ? graphics_border : colour_select[3:0];
        colour=border_colour;pair=0;bit_index=0;ink_cursor=0;ink_glyph=0;ink_bit=0;
        if(area && enabled && ok) begin
            if(g2) begin
                bit_index=7-32'(hpos[2:0]);
                colour={intensity_pixels[bit_index[2:0]],red_pixels[bit_index[2:0]],
                        green_pixels[bit_index[2:0]],blue_pixels[bit_index[2:0]]} & colour_select[3:0];
            end else if(graphics) begin
                pair=2'(blue_pixels >> pair_shift);
                if(pair==0) colour=colour_select[3:0];
                else begin
                    case(pair)
                        1:colour=colour_select[5] || mode_control[2] ? 4'h3 : 4'h2;
                        2:colour=colour_select[5] ? 4'h5 : 4'h4;
                        default:colour=colour_select[5] || mode_control[2] ? 4'h7 : 4'h6;
                    endcase
                    colour[3]=colour_select[4];
                end
            end else begin
                ink_bit=alpha80 ? ~hpos[2:0] : ~hpos[3:1];
                ink_cursor=cursor;
                ink_glyph=!(mode_control[5] && attribute[7] && frame_count[4]);
                colour={attribute[7] && !mode_control[5],attribute[6:4]};
            end
        end
    end
    always @(posedge clk) begin
        if(reset) begin
            selected<=0;horizontal_on<=1;vertical_on<=1;max_raster<=7;
            cursor_start<=6;cursor_end<=7;start_address<=0;cursor_address<=0;
            hpos<=0;vpos<=0;row_address<=0;raster_line<=0;frame_count<=0;
            held_word<=0;held_attribute<=0;held_ok<=0;held_cursor<=0;
            pixel_active<=0;dot_colour<=0;dot_foreground<=0;dot_cursor<=0;dot_glyph<=0;dot_bit<=0;underflow<=0;line_tick<=0;frame_tick<=0;
        end else begin
            line_tick<=0;frame_tick<=0;
            if(io_write && io_address[9:3]==7'h7a) begin
                if(!io_address[0]) selected<=io_data[4:0];
                else case(selected)
                    1:horizontal_on<=io_data!=0;
                    6:vertical_on<=io_data!=0;
                    9:max_raster<=io_data[4:0];
                    10:cursor_start<=io_data[4:0];
                    11:cursor_end<=io_data[4:0];
                    12:start_address[13:8]<=io_data[5:0];
                    13:start_address[7:0]<=io_data;
                    14:cursor_address[13:8]<=io_data[5:0];
                    15:cursor_address[7:0]<=io_data;
                    default:begin end
                endcase
            end
            if(dot_ce) begin
                pixel_active<=area && enabled;
                dot_colour<=colour;dot_foreground<=attribute[3:0];
                dot_cursor<=ink_cursor;dot_glyph<=ink_glyph;dot_bit<=ink_bit;
                if(unit_start) begin
                    held_word<=word_data;
                    held_attribute<=character_pair[15:8];held_ok<=word_valid;held_cursor<=cursor_now;
                    if(enabled && !word_valid) underflow<=1;
                end
                if(32'(hpos)==H_TOTAL-1) begin
                    hpos<=0;line_tick<=1;
                    // TR1.11.3/1.11.5: blink transitions synchronize to flyback.
                    if(vpos==199) frame_count<=frame_count+1'b1;
                    if(32'(vpos)==V_TOTAL-1) begin
                        vpos<=0;frame_tick<=1;
                        row_address<=start_address[12:0];raster_line<=0;
                    end else begin
                        vpos<=vpos+1'b1;
                        if(raster_line==max_raster) begin
                            raster_line<=0;
                            row_address<=row_address+(graphics || !alpha80 ? 13'd40 : 13'd80);
                        end else raster_line<=raster_line+1'b1;
                    end
                end else hpos<=hpos+1'b1;
            end
            if(invalidate) held_ok<=0;
        end
    end
endmodule
