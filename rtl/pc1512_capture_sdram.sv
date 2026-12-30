// SPDX-License-Identifier: GPL-3.0-or-later
`timescale 1ns/1ps
// SDRAM/VDU plus coherent snapshot primitive; no native 40041 row/phase claim.
// No CPU, raster, ROM, PLL, pad I/O or external SDRAM timing qualification.
module pc1512_capture_sdram #(parameter integer CLOCK_MHZ=96,INDEX_SHIFT=0,SLIDING=0)(
 input wire memory_clk,
    input wire clk,cold_reset,vdu_reset,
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
    input wire [5:0] read_index,output wire [31:0] read_data,input wire capture_cancel,
    output wire initialized,
    output wire [12:0] sd_address,output wire [1:0] sd_bank,
    output wire sd_cs_n,sd_ras_n,sd_cas_n,sd_we_n,sd_cke,
    output wire [1:0] sd_dqm,output wire [15:0] dq_o,
    output wire dq_oe,input wire [15:0] dq_i
);
    wire [3:0] write_planes;wire [1:0] read_plane;
    /* verilator lint_off UNUSEDSIGNAL */ wire graphics,graphics2; /* verilator lint_on UNUSEDSIGNAL */
    wire vvalid,vready,vwrite,vrsp,vack;
    wire [22:0] vaddress,faddress;wire [31:0] vwdata,vrdata,frdata;wire [3:0] vmask;
    wire fvalid,fready,frsp,fack;
    wire [2:0] ready,response_valid;
    wire [95:0] response_data;
    pc1512_vdu_plane_regs regs(
        .clk(clk),.reset(cold_reset || vdu_reset),.io_write(io_write),
        .io_address(io_address),.io_data(io_data),.mode_control(mode_control),
        .colour_select(colour_select),.write_planes(write_planes),.read_plane(read_plane),
        .border(border),.graphics(graphics),.graphics2(graphics2)
    );
    pc1512_vdu_memory_port cpu_port(
        .clk(clk),.cold_reset(cold_reset),.vdu_reset(vdu_reset),.graphics(graphics),
        .write_planes(write_planes),.read_plane(read_plane),
        .cpu_valid(cpu_valid),.cpu_ready(cpu_ready),.cpu_write(cpu_write),
        .cpu_address(cpu_address),.cpu_wdata(cpu_wdata),.cpu_rsp_valid(cpu_rsp_valid),
        .cpu_rsp_ready(cpu_rsp_ready),.cpu_rdata(cpu_rdata),.cpu_error(cpu_error),
        .mem_valid(vvalid),.mem_ready(vready),.mem_write(vwrite),.mem_address(vaddress),
        .mem_wdata(vwdata),.mem_byte_enable(vmask),
        .mem_rsp_valid(vrsp),.mem_rsp_ready(vack),.mem_rdata(vrdata)
    );
    wire cpu_commit=vvalid && vready && vwrite;
    wire sys_commit=sys_valid && sys_ready && sys_write;
    pc1512_capture_block #(.INDEX_SHIFT(INDEX_SHIFT),.SLIDING(SLIDING)) capture(
        .clk(clk),.cold_reset(cold_reset),.cancel(capture_cancel || vdu_reset),
        .prepare_graphics(graphics),.prepare_valid(prepare_valid),.prepare_ready(prepare_ready),.prepare_base(prepare_base),
        .prepared(prepared),.capture_valid(capture_valid),.capture_ready(capture_ready),
        .captured(captured),.capture_missed(capture_missed),.capture_event(capture_event),.active_valid(active_valid),.active_base(active_base),
        .read_index(read_index),.read_data(read_data),
        .snoop_valid(cpu_commit || sys_commit),
        .snoop_address(cpu_commit ? vaddress : sys_address),
        .snoop_data(cpu_commit ? vwdata : sys_wdata),
        .snoop_mask(cpu_commit ? vmask : sys_byte_enable),
        .mem_valid(fvalid),.mem_ready(fready),.mem_address(faddress),
        .mem_rsp_valid(frsp),.mem_rsp_ready(fack),.mem_rdata(frdata)
    );
    assign {fready,vready,sys_ready}=ready;
    assign {frsp,vrsp,sys_rsp_valid}=response_valid;
    assign {frdata,vrdata,sys_rdata}=response_data;
    pc1512_sdram_multiport #(.CLOCK_MHZ(CLOCK_MHZ)) memory(.memory_clk(memory_clk),
        .clk(clk),.cold_reset(cold_reset),.req_valid({fvalid,vvalid,sys_valid}),.req_ready(ready),
        .req_write({1'b0,vwrite,sys_write}),.req_address({faddress,vaddress,sys_address}),
        .req_wdata({32'b0,vwdata,sys_wdata}),.req_byte_enable({4'b0,vmask,sys_byte_enable}),
        .rsp_valid(response_valid),.rsp_ready({fack,vack,sys_rsp_ready}),.rsp_rdata(response_data),
        .initialized(initialized),.sd_address(sd_address),.sd_bank(sd_bank),
        .sd_cs_n(sd_cs_n),.sd_ras_n(sd_ras_n),.sd_cas_n(sd_cas_n),.sd_we_n(sd_we_n),
        .sd_cke(sd_cke),.sd_dqm(sd_dqm),.dq_o(dq_o),.dq_oe(dq_oe),.dq_i(dq_i)
    );
endmodule
