// SPDX-License-Identifier: GPL-3.0-or-later
`timescale 1ns/1ps
// Functional integration; external capture event and dot enable, no native ASIC phase.
module pc1512_vdu_pipeline #(parameter integer CLOCK_MHZ=96,INDEX_SHIFT=0,AUTO_ROWS=0)(
 input wire memory_clk,
    input wire clk,cold_reset,vdu_reset,
    input wire lightpen_input,lightpen_switch_off,
    input wire io_write,input wire [15:0] io_address,input wire [7:0] io_data,
    output wire [5:0] mode_control,colour_select,output wire [3:0] border,
    input wire cpu_valid,output wire cpu_ready,input wire cpu_write,
    input wire [19:0] cpu_address,input wire [7:0] cpu_wdata,
    output wire cpu_rsp_valid,input wire cpu_rsp_ready,output wire [7:0] cpu_rdata,
    output wire cpu_error,
    input wire sys_valid,output wire sys_ready,input wire sys_write,
    input wire [22:0] sys_address,input wire [31:0] sys_wdata,input wire [3:0] sys_byte_enable,
    output wire sys_rsp_valid,input wire sys_rsp_ready,output wire [31:0] sys_rdata,
    input wire prepare_valid,output wire prepare_ready,input wire [22:0] prepare_base,
    output wire prepared,input wire capture_valid,output wire capture_ready,
    output wire captured,capture_missed,capture_event,active_valid,output wire [22:0] active_base,
    input wire capture_cancel,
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
    wire [5:0] read_index;wire [31:0] read_data,word_data;
    wire [13:0] word_address;wire unit_start;
    wire [13:0] next_unit_address,line_end_address,next_line_address,scan_address;
    wire last_unit,auto_prepare,auto_capture,auto_cancel;wire [22:0] auto_base;
    // CPU mapping registers stay immediate. A changed scan layout starts a
    // fresh capture epoch; accepted SDRAM/CPU transactions are drained normally.
    wire cut;
    reg [2:0] previous_layout;
    reg image_usable;
    wire [2:0] layout={mode_control[4],mode_control[1:0]};
    wire mode_change=AUTO_ROWS!=0 && layout!=previous_layout;
    wire height_change;
    wire reconfigure=AUTO_ROWS!=0 && (mode_change || height_change);
    always @(posedge clk) begin
        if(cold_reset || vdu_reset) begin previous_layout<=0;image_usable<=0;end
        else begin
            previous_layout<=layout;
            if(reconfigure) image_usable<=0;
            else if(cut) image_usable<=1;
        end
    end
    wire do_prepare=AUTO_ROWS!=0 ? auto_prepare && !reconfigure : prepare_valid;
    wire do_capture=AUTO_ROWS!=0 ? auto_capture && !reconfigure : capture_valid;
    wire do_cancel=AUTO_ROWS!=0 ? auto_cancel || reconfigure : capture_cancel;
    wire [22:0] selected_base=AUTO_ROWS!=0 ? auto_base : prepare_base;
    assign cut=do_capture && capture_ready;
    generate if(AUTO_ROWS!=0) begin : automatic_rows
        pc1512_row_scheduler scheduler(
            .clk(clk),.reset(cold_reset || vdu_reset),.reconfigure(reconfigure),.initialized(initialized),.dot_ce(dot_ce),
            .unit_start(unit_start),.last_unit(last_unit),.graphics(mode_control[1]),
            .hpos(hpos),.vpos(vpos),.word_address(word_address),.next_unit_address(next_unit_address),
            .line_end_address(line_end_address),.next_line_address(next_line_address),
            .prepare_valid(auto_prepare),.prepare_ready(prepare_ready),.prepare_base(auto_base),
            .prepared(prepared),.capture_ready(capture_ready),.capture_valid(auto_capture),.cancel(auto_cancel),
            .scan_address(scan_address),.deadline_missed(deadline_missed),.deadline_event(deadline_event),.started(auto_started)
        );
    end else begin : explicit_rows
        assign auto_prepare=0;assign auto_capture=0;assign auto_cancel=0;assign auto_base=0;
        assign scan_address=word_address;assign deadline_missed=0;assign deadline_event=0;assign auto_started=0;
    end endgenerate
    pc1512_capture_sdram #(.CLOCK_MHZ(CLOCK_MHZ),.INDEX_SHIFT(INDEX_SHIFT),.SLIDING(AUTO_ROWS)) memory(.memory_clk(memory_clk),
        .clk(clk),
        .cold_reset(cold_reset),
        .vdu_reset(vdu_reset),
        .io_write(io_write),
        .io_address(io_address),
        .io_data(io_data),
        .mode_control(mode_control),
        .colour_select(colour_select),
        .border(border),
        .cpu_valid(cpu_valid),
        .cpu_ready(cpu_ready),
        .cpu_write(cpu_write),
        .cpu_address(cpu_address),
        .cpu_wdata(cpu_wdata),
        .cpu_rsp_valid(cpu_rsp_valid),
        .cpu_rsp_ready(cpu_rsp_ready),
        .cpu_rdata(cpu_rdata),
        .cpu_error(cpu_error),
        .sys_valid(sys_valid),
        .sys_ready(sys_ready),
        .sys_write(sys_write),
        .sys_address(sys_address),
        .sys_wdata(sys_wdata),
        .sys_byte_enable(sys_byte_enable),
        .sys_rsp_valid(sys_rsp_valid),
        .sys_rsp_ready(sys_rsp_ready),
        .sys_rdata(sys_rdata),
        .prepare_valid(do_prepare),
        .prepare_ready(prepare_ready),
        .prepare_base(selected_base),
        .prepared(prepared),
        .capture_valid(do_capture),
        .capture_ready(capture_ready),
        .captured(captured),
        .capture_missed(capture_missed),.capture_event(capture_event),
        .active_valid(active_valid),
        .active_base(active_base),
        .read_index(read_index),
        .read_data(read_data),
        .capture_cancel(do_cancel),
        .initialized(initialized),
        .sd_address(sd_address),
        .sd_bank(sd_bank),
        .sd_cs_n(sd_cs_n),
        .sd_ras_n(sd_ras_n),
        .sd_cas_n(sd_cas_n),
        .sd_we_n(sd_we_n),
        .sd_cke(sd_cke),
        .sd_dqm(sd_dqm),
        .dq_o(dq_o),
        .dq_oe(dq_oe),
        .dq_i(dq_i)
    );
    pc1512_capture_scan #(.INDEX_SHIFT(INDEX_SHIFT),.SLIDING(AUTO_ROWS)) scan(
        .clk(clk),.reset(cold_reset || vdu_reset),.flush(cut || do_cancel),
        .active_valid(active_valid && (AUTO_ROWS==0 || image_usable)),.active_base(active_base),.graphics(mode_control[1]),.word_address(scan_address),
        .read_index(read_index),.read_data(read_data),.word_valid(scan_word_valid),
        .word_data(word_data),.level(fifo_level)
    );
    // Logical active-high optical input, synchronized continuously. No debounce.
    // Warm reset gates events but does not manufacture a new edge from a held input.
    (* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *)
    reg pen_meta=0,pen_sync=0,switch_meta=1,switch_sync=1;
    reg pen_previous=0;
    wire lightpen_pulse=pen_sync && !pen_previous && !cold_reset && !vdu_reset;
    always @(posedge clk) begin
        pen_meta<=lightpen_input;pen_sync<=pen_meta;pen_previous<=pen_sync;
        switch_meta<=lightpen_switch_off;switch_sync<=switch_meta;
    end
    wire pen_latched;
    wire pen_clear=io_write && io_address[9:0]==10'h3db;
    wire pen_set=io_write && io_address[9:0]==10'h3dc;
    // First strobe after clear captures; software set has the same effect.
    // TR1 does not describe the capture rule; the first event after a clear wins.
    wire pen_capture=!cold_reset && !vdu_reset && !pen_latched && !pen_clear &&
                     (lightpen_pulse || pen_set);
    wire raster_read_valid,status_read_valid;
    wire [7:0] raster_rdata,status_rdata;
    pc1512_vdu_status status_regs(.clk(clk),.reset(cold_reset || vdu_reset),
        .io_read(io_read),.io_write(io_write),.io_address(io_address),
        .frame_flyback(frame_flyback),.lightpen_switch_off(switch_sync),.lightpen_pulse(lightpen_pulse),
        .io_read_valid(status_read_valid),.io_rdata(status_rdata),.lightpen_latched(pen_latched));
    assign io_read_valid=status_read_valid || raster_read_valid;
    assign io_rdata=status_read_valid ? status_rdata : raster_rdata;
    pc1512_raster raster(
        .invalidate(reconfigure),.height_change(height_change),.lightpen_pulse(pen_capture),
        .clk(clk),.reset(cold_reset || vdu_reset),.dot_ce(dot_ce),
        .mode_control(mode_control),.colour_select(colour_select),.graphics_border(border),
        .io_write(io_write),.io_read(io_read),.io_address(io_address),.io_data(io_data),
        .io_read_valid(raster_read_valid),.io_rdata(raster_rdata),.hpos(hpos),.vpos(vpos),
        .word_address(word_address),.unit_start(unit_start),
        .next_unit_address(next_unit_address),.line_end_address(line_end_address),
        .next_line_address(next_line_address),.last_unit(last_unit),
        .word_valid(scan_word_valid && scan_address==word_address),.word_data(word_data),
        .glyph_fetch(glyph_fetch),.glyph_character(glyph_character),.glyph_row(glyph_row),.glyph_bits(glyph_bits),
        .pixel_active(pixel_active),.pixel_irgb(pixel_irgb),.frame_flyback(frame_flyback),
        .word_miss(word_miss),.underflow(underflow),.line_tick(line_tick),.frame_tick(frame_tick)
    );
endmodule
