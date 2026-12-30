// SPDX-License-Identifier: GPL-3.0-or-later
`timescale 1ns/1ps
// Synchronous RAM FIFO with a registered first word. Total capacity DEPTH
// includes the output register; RAM is never reset or read while empty.
module pc1512_scan_fifo #(parameter integer DEPTH=32)(
    input wire clk,reset,
    input wire in_valid,output wire in_ready,input wire [31:0] in_data,
    output reg out_valid,input wire out_ready,output reg [31:0] out_data,
    output wire [$clog2(DEPTH):0] level
);
    localparam integer PW=$clog2(DEPTH);
    // Capacity includes output word: simultaneous read/write can never use
    // the same RAM address (empty forbids read; full RAM forbids write).
    (* ramstyle="M9K, no_rw_check" *) reg [31:0] words[0:DEPTH-1];
    reg [PW-1:0] wr_ptr,rd_ptr;
    reg [PW:0] stored;
    wire pop=out_valid && out_ready && !reset;
    assign level=stored+{{PW{1'b0}},out_valid};
    assign in_ready=!reset && (32'(level)<DEPTH || pop);
    wire push=in_valid && in_ready;
    wire fetch=!reset && stored!=0 && (!out_valid || out_ready);
    always @(posedge clk) begin
        if(push) words[wr_ptr]<=in_data;
        if(fetch) out_data<=words[rd_ptr];
    end
    always @(posedge clk) begin
        if(reset) begin stored<=0;wr_ptr<=0;rd_ptr<=0;out_valid<=0;end
        else begin
            case({push,fetch})
                2'b10: stored<=stored+1'b1;
                2'b01: stored<=stored-1'b1;
                default: begin end
            endcase
            if(push) wr_ptr<=wr_ptr+1'b1;
            if(fetch) begin rd_ptr<=rd_ptr+1'b1;out_valid<=1;end
            else if(pop) out_valid<=0;
        end
    end
endmodule
