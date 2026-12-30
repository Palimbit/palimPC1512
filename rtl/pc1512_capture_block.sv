// SPDX-License-Identifier: GPL-3.0-or-later
`timescale 1ns/1ps
// Coherent 64-word snapshot primitive. INDEX_SHIFT is an experimental mapping
// parameter, NOT a recovered 40041 RAS equation. No automatic raster trigger.
// All writes, including loader/DMA, must be snooped at backend acceptance.
module pc1512_capture_block #(parameter integer INDEX_SHIFT=0,SLIDING=0)(
    input wire clk,cold_reset,cancel,
    input wire prepare_graphics,
    input wire prepare_valid,output wire prepare_ready,input wire [22:0] prepare_base,
    output wire prepared,input wire capture_valid,output wire capture_ready,
    output wire capture_event,output reg captured,output reg capture_missed,output reg active_valid,output reg [22:0] active_base,
    input wire [5:0] read_index,output wire [31:0] read_data,
    input wire snoop_valid,input wire [22:0] snoop_address,
    input wire [31:0] snoop_data,input wire [3:0] snoop_mask,
    output wire mem_valid,input wire mem_ready,output wire [22:0] mem_address,
    input wire mem_rsp_valid,output wire mem_rsp_ready,input wire [31:0] mem_rdata
);
    assign capture_event=!cold_reset && capture_valid && !capture_ready && !cancel;
    localparam [22:0] INDEX_MASK=23'h3f << INDEX_SHIFT;
    reg active,building,pending,discard,wrap_graphics;
    reg [22:0] base;reg [6:0] remaining;
    reg [5:0] next_index,pending_index;
    // Loads complete in index order, one outstanding read.
    reg [6:0] loaded_count;
    reg [31:0] patch_data;reg [3:0] patch_mask;
    wire [22:0] wrap_mask=wrap_graphics ? 23'h1fff : 23'hfff;
    wire [22:0] snoop_delta=(snoop_address-base) & wrap_mask;
    wire [5:0] snoop_index=SLIDING!=0 ? snoop_delta[5:0] : 6'(snoop_address >> INDEX_SHIFT);
    wire hit=snoop_valid && building && !cancel &&
             (SLIDING!=0 ? ((snoop_address & ~wrap_mask)==(base & ~wrap_mask) && snoop_delta<64) :
                        ((snoop_address & ~INDEX_MASK)==base));
    wire patch_hit=hit && pending && snoop_index==pending_index;
    wire stored_hit=hit && ({1'b0,snoop_index}<loaded_count);
    assign prepare_ready=!building && !pending && !discard && !cold_reset && !cancel;
    assign prepared=building && remaining==0 && !pending && !discard;
    assign capture_ready=prepared && !cancel && !cold_reset;
    assign mem_valid=building && remaining!=0 && !pending && !cancel && !cold_reset;
    assign mem_address=SLIDING!=0 ? (base & ~wrap_mask) | ((base+{17'b0,next_index}) & wrap_mask) :
                               base | ({17'b0,next_index} << INDEX_SHIFT);
    // One RAM write port: an accepted write to an already loaded DIFFERENT
    // word wins. Hold a completed read response until that port is available.
    assign mem_rsp_ready=pending && !cold_reset &&
        (discard || cancel || !(stored_hit && snoop_index!=pending_index));
    function [31:0] merge(input [31:0] old,input [31:0] data,input [3:0] mask);
        integer b;begin
            merge=old;
            for(b=0;b<4;b=b+1) if(mask[b]) merge[b*8+:8]=data[b*8+:8];
        end
    endfunction
    wire [31:0] patched=merge(mem_rdata,patch_data,patch_mask);
    wire [31:0] filled=patch_hit ? merge(patched,snoop_data,snoop_mask) : patched;
    wire fill_accept=mem_rsp_valid && mem_rsp_ready;
    wire buffer_write=!cold_reset && !cancel && !discard && (fill_accept || stored_hit);
    wire [6:0] buffer_address={!active,fill_accept ? pending_index : snoop_index};
    wire [3:0] buffer_mask=fill_accept ? 4'hf : snoop_mask;
    wire [31:0] buffer_data=fill_accept ? filled : snoop_data;
    pc1512_capture_ram storage(
        .clk(clk),.write_enable(buffer_write),.write_address(buffer_address),
        .read_address({active,read_index}),.write_data(buffer_data),
        .byte_enable(buffer_mask),.read_data(read_data)
    );
    always @(posedge clk) begin
        if(cold_reset) begin
            active<=0;building<=0;pending<=0;discard<=0;wrap_graphics<=0;base<=0;remaining<=0;
            next_index<=0;pending_index<=0;loaded_count<=0;patch_data<=0;patch_mask<=0;
            active_valid<=0;active_base<=0;captured<=0;capture_missed<=0;
        end else begin
            captured<=0;
            if(capture_valid && !capture_ready && !cancel) capture_missed<=1;
            if(cancel) begin
                building<=0;remaining<=0;loaded_count<=0;
                if(pending && !(mem_rsp_valid && mem_rsp_ready)) discard<=1;
                else begin pending<=0;discard<=0;end
            end else if(discard) begin
                if(mem_rsp_valid && mem_rsp_ready) begin pending<=0;discard<=0;end
            end else begin
                if(prepare_valid && prepare_ready) begin
                    base<=SLIDING!=0 ? prepare_base : prepare_base & ~INDEX_MASK;
                    wrap_graphics<=prepare_graphics;remaining<=64;next_index<=0;
                    loaded_count<=0;building<=1;
                end
                if(mem_valid && mem_ready) begin
                    pending<=1;pending_index<=next_index;next_index<=next_index+1'b1;
                    remaining<=remaining-1'b1;patch_mask<=0;
                end
                if(patch_hit) begin
                    patch_data<=merge(patch_data,snoop_data,snoop_mask);
                    patch_mask<=patch_mask | snoop_mask;
                end
                if(mem_rsp_valid && mem_rsp_ready) begin
                    pending<=0;loaded_count<=loaded_count+7'd1;
                end
                if(capture_valid && capture_ready) begin
                    // Same-edge accepted write is ordered BEFORE capture in
                    // this abstract contract, not asserted as physical ASIC timing.
                    active<=!active;active_valid<=1;active_base<=base;
                    building<=0;loaded_count<=0;captured<=1;
                end
            end
        end
    end
endmodule
