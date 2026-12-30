// SPDX-License-Identifier: GPL-3.0-or-later
`timescale 1ns/1ps
// Digital RGBS transport for the SiDi DAC, not voltage/pin/cable qualification.
// sync, picture, blank and pixel inputs refer to the SAME sampled dot.
// Conventional RGBI palette (including brown); not calibrated PC-CM analogue.
module pc1512_rgb_scart(
    input wire clk,reset,sample_valid,sample_hsync_n,sample_vsync_n,
    input wire sample_picture,sample_blank,sample_enabled,
    input wire pixel_active,input wire [3:0] pixel_irgb,sample_border,
    output reg video_ce,hsync_n,vsync_n,csync_n,tv_blank,
    output reg [5:0] red,green,blue
);
    reg [3:0] irgb;
    always @* begin
        irgb=0;
        if(!sample_blank && sample_enabled)
            // TR1 1.11.5: zero R1/R6 fills the picture with border colour.
            irgb=sample_picture && pixel_active ? pixel_irgb : sample_border;
    end
    always @(posedge clk) begin
        if(reset) begin
            video_ce<=0;hsync_n<=1;vsync_n<=1;csync_n<=1;tv_blank<=1;
            red<=0;green<=0;blue<=0;
        end else begin
            video_ce<=sample_valid;
            if(sample_valid) begin
                hsync_n<=sample_hsync_n;vsync_n<=sample_vsync_n;
                // Provisional serrated composite: XOR active H/V, no half-lines
                // or equalizing pulses. This is not an asserted native NSYNC.
                csync_n<=!(sample_hsync_n ^ sample_vsync_n);
                tv_blank<=sample_blank;
                red<={3{irgb[2],irgb[3]}};
                green<=irgb==4'h6 ? 6'd21 : {3{irgb[1],irgb[3]}};
                blue<={3{irgb[0],irgb[3]}};
            end
        end
    end
endmodule
