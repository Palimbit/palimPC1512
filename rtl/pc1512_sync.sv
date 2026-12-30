// SPDX-License-Identifier: GPL-3.0-or-later
`timescale 1ns/1ps
// Nominal sync positions; the 40041 gate array equations are not documented.
// Coordinates come from the existing beam: no second timebase or stall input.
module pc1512_sync #(
    parameter integer H_SYNC_START=720,H_SYNC_END=800,V_SYNC_START=224,V_SYNC_END=240
)(
    input wire clk,reset,dot_ce,input wire [9:0] hpos,input wire [8:0] vpos,
    output reg sample_valid,hsync_n,vsync_n,picture
);
    always @(posedge clk) begin
        if(reset) begin sample_valid<=0;hsync_n<=1;vsync_n<=1;picture<=0;end
        else begin
            sample_valid<=dot_ce;
            if(dot_ce) begin
                hsync_n<=!(32'(hpos)>=H_SYNC_START && 32'(hpos)<H_SYNC_END);
                vsync_n<=!(32'(vpos)>=V_SYNC_START && 32'(vpos)<V_SYNC_END);
                picture<=hpos<640 && vpos<200;
            end
        end
    end
endmodule
