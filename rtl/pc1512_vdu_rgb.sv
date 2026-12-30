// SPDX-License-Identifier: GPL-3.0-or-later
`timescale 1ns/1ps
// Full VDU + fixed sync profile + RGBS transport; VGA adaptation stays external.
module pc1512_vdu_rgb #(parameter integer CLOCK_MHZ=48,
    H_BLANK_START=688,H_BLANK_END=864,V_BLANK_START=220,V_BLANK_END=246)(
 input wire memory_clk,
    input wire clk,cold_reset,vdu_reset,
    input wire lightpen_input,lightpen_switch_off,
    output wire video_ce,hsync_n,vsync_n,csync_n,tv_blank,
    output wire [5:0] red,green,blue,
    input wire io_write,input wire [15:0] io_address,input wire [7:0] io_data,
    output wire [5:0] mode_control,colour_select,output wire [3:0] border,
    input wire cpu_valid,output wire cpu_ready,input wire cpu_write,
    input wire [19:0] cpu_address,input wire [7:0] cpu_wdata,
    output wire cpu_rsp_valid,input wire cpu_rsp_ready,output wire [7:0] cpu_rdata,
    output wire cpu_error,
    input wire sys_valid,output wire sys_ready,input wire sys_write,
    input wire [22:0] sys_address,input wire [31:0] sys_wdata,input wire [3:0] sys_byte_enable,
    output wire sys_rsp_valid,input wire sys_rsp_ready,output wire [31:0] sys_rdata,
    output wire captured,capture_missed,capture_event,active_valid,output wire [22:0] active_base,
    input wire dot_ce,io_read,
    output wire io_read_valid,output wire [7:0] io_rdata,
    output wire glyph_fetch,output wire [7:0] glyph_character,output wire [2:0] glyph_row,input wire [7:0] glyph_bits,
    output wire [9:0] hpos,output wire [8:0] vpos,
    output wire pixel_active,output wire [3:0] pixel_irgb,
    output wire frame_flyback,underflow,line_tick,frame_tick,word_miss,
    output wire [5:0] fifo_level,output wire scan_word_valid,
    output wire deadline_missed,deadline_event,auto_started,
    output wire initialized,
    output wire [12:0] sd_address,output wire [1:0] sd_bank,
    output wire sd_cs_n,sd_ras_n,sd_cas_n,sd_we_n,sd_cke,
    output wire [1:0] sd_dqm,output wire [15:0] dq_o,
    output wire dq_oe,input wire [15:0] dq_i
);
    pc1512_vdu_auto #(.CLOCK_MHZ(CLOCK_MHZ)) core(.memory_clk(memory_clk),.*);
    wire sample_valid,sample_hsync_n,sample_vsync_n,sample_picture;
    reg sample_blank,sample_enabled;reg [3:0] sample_border;
    // This reset reaches registers that take it synchronously and registers that
    // take it asynchronously, all of them on clk.
    /* verilator lint_off SYNCASYNCNET */ wire reset=cold_reset || vdu_reset; /* verilator lint_on SYNCASYNCNET */
    pc1512_sync sync_profile(
        .clk(clk),.reset(reset),.dot_ce(dot_ce),.hpos(hpos),.vpos(vpos),
        .sample_valid(sample_valid),.hsync_n(sample_hsync_n),.vsync_n(sample_vsync_n),.picture(sample_picture)
    );
    // Output-only porches are provisional. They do not gate the beam, FIFO,
    // captures or memory access, and are not claimed as the native BLACK pin.
    always @(posedge clk) begin
        if(reset) begin sample_blank<=1;sample_enabled<=0;sample_border<=0;end
        else if(dot_ce) begin
            sample_blank<=(32'(hpos)>=H_BLANK_START && 32'(hpos)<H_BLANK_END) ||
                          (32'(vpos)>=V_BLANK_START && 32'(vpos)<V_BLANK_END);
            sample_enabled<=mode_control[3];
            sample_border<=mode_control[1] && mode_control[4] ? border : colour_select[3:0];
        end
    end
    pc1512_rgb_scart rgb_transport(
        .clk(clk),.reset(reset),.sample_valid(sample_valid),
        .sample_hsync_n(sample_hsync_n),.sample_vsync_n(sample_vsync_n),
        .sample_picture(sample_picture),.sample_blank(sample_blank),
        .sample_enabled(sample_enabled),.pixel_active(pixel_active),.pixel_irgb(pixel_irgb),
        .sample_border(sample_border),.video_ce(video_ce),.hsync_n(hsync_n),.vsync_n(vsync_n),
        .csync_n(csync_n),.tv_blank(tv_blank),.red(red),.green(green),.blue(blue)
    );
endmodule
