// SPDX-License-Identifier: GPL-3.0-or-later
`timescale 1ns/1ps
// Experimental word-row mapping, not a recovered 40041 RAS/CAS equation.
// Stream ONLY the frozen image into the real FIFO. CPU writes never patch it.
module pc1512_capture_scan #(
    parameter integer INDEX_SHIFT=0,DEPTH=32,SLIDING=0,
    parameter [22:0] VRAM_BASE=23'h080000
)(
    input wire clk,reset,flush,active_valid,graphics,input wire [22:0] active_base,
    input wire [13:0] word_address,
    output wire [5:0] read_index,input wire [31:0] read_data,
    output wire word_valid,output wire [31:0] word_data,
    output wire [$clog2(DEPTH):0] level
);
    localparam [22:0] INDEX_MASK=23'h3f << INDEX_SHIFT;
    wire [22:0] address=VRAM_BASE+{9'b0,word_address};
    wire [22:0] wrap_mask=graphics ? 23'h1fff : 23'hfff;
    wire [22:0] delta=(address-active_base) & wrap_mask;
    wire hit=active_valid && (SLIDING!=0 ?
        ((address & ~wrap_mask)==(active_base & ~wrap_mask) && delta<64) :
        ((address & ~INDEX_MASK)==active_base));
    wire [5:0] requested=SLIDING!=0 ? delta[5:0] : 6'(address >> INDEX_SHIFT);
    reg running,pending;reg [5:0] head,next_read;
    wire [5:0] following=head+6'd1;
    wire jump=running && requested!=head && requested!=following;
    wire clear=reset || flush || !hit || jump;
    wire in_ready,out_valid;
    wire pop=running && requested==following && !clear && out_valid;
    // Reserve one slot for the synchronous image read. Keeping one read
    // outstanding avoids depending on same-address RAM collision semantics.
    wire issue=running && !pending && 32'(level)<DEPTH && !clear;
    assign read_index=next_read;
    assign word_valid=running && hit && !clear && out_valid && requested==head;
    pc1512_scan_fifo #(.DEPTH(DEPTH)) fifo(
        .clk(clk),.reset(clear),.in_valid(pending && !clear),.in_ready(in_ready),
        .in_data(read_data),.out_valid(out_valid),.out_ready(pop),
        .out_data(word_data),.level(level)
    );
    always @(posedge clk) begin
        if(clear) begin running<=0;pending<=0;head<=0;next_read<=0;end
        else begin
            if(!running) begin running<=1;head<=requested;next_read<=requested;end
            if(issue) begin pending<=1;end
            if(pending && in_ready) begin pending<=0;next_read<=next_read+1'b1;end
            if(pop) head<=following;
        end
    end
endmodule
