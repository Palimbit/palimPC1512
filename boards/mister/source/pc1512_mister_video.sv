// SPDX-License-Identifier: GPL-3.0-or-later
module pc1512_mister_video(
    input wire clk, reset, bios_ready, error_status,
    input wire [14:0] bios_bytes,
    input wire [9:0] beam_x,
    input wire [8:0] beam_y,
    input wire ce_in, hs_n, vs_n,
    input wire [5:0] red_in, green_in, blue_in,
    output reg ce, hs, vs, de,
    output reg [7:0] red, green, blue
);
    // VDU samples the beam and then registers RGBS on the next service edge.
    reg [9:0] sample_x, pixel_x;
    reg [8:0] sample_y, pixel_y;
    reg show_status;
    wire picture = pixel_x < 640 && pixel_y < 200;
    wire [7:0] status_red, status_green, status_blue;
    pc1512_mister_startup status_picture(
        .x(pixel_x), .y({pixel_y[7:0], 1'b0}), .ready(bios_ready),
        .errors({4'b0, error_status}), .progress({1'b0, bios_bytes}),
        .red(status_red), .green(status_green), .blue(status_blue)
    );

    always @(posedge clk) begin
        sample_x <= beam_x;
        sample_y <= beam_y;
        pixel_x <= sample_x;
        pixel_y <= sample_y;
        if (reset) begin
            show_status <= 1;
            ce <= 0;
            hs <= 0;
            vs <= 0;
            de <= 0;
            {red, green, blue} <= 0;
        end else begin
            ce <= ce_in;
            if (ce_in) begin
                hs <= !hs_n;
                vs <= !vs_n;
                de <= picture;
                if (!vs_n) show_status <= !bios_ready;
                // Overlay changes the colour only. HDMI always gets the same
                // rectangular active area and the native sync and pixel cadence.
                if (!picture)
                    {red, green, blue} <= 0;
                else if (show_status)
                    {red, green, blue} <= {status_red, status_green, status_blue};
                else
                    {red, green, blue} <= {red_in, red_in[5:4], green_in, green_in[5:4], blue_in, blue_in[5:4]};
            end
        end
    end
endmodule
