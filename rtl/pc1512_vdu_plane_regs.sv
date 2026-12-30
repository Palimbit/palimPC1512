// SPDX-License-Identifier: GPL-3.0-or-later
// Functional register contract from Amstrad Technical Reference 1.11.3.
// io_write is a single accepted transaction pulse, not an ISA bus waveform.
module pc1512_vdu_plane_regs (
    input  wire       clk,
    input  wire       reset,
    input  wire       io_write,
    /* verilator lint_off UNUSEDSIGNAL */ input  wire [15:0] io_address, /* verilator lint_on UNUSEDSIGNAL */
    /* verilator lint_off UNUSEDSIGNAL */ input  wire [7:0] io_data, /* verilator lint_on UNUSEDSIGNAL */
    output reg  [5:0] mode_control,
    output reg  [5:0] colour_select,
    output reg  [3:0] write_planes,
    output reg  [1:0] read_plane,
    output reg  [3:0] border,
    output wire       graphics,
    output wire       graphics2
);
    assign graphics = mode_control[1];
    assign graphics2 = mode_control[1] & mode_control[4];
    wire next_graphics2 = io_data[1] & io_data[4];

    always @(posedge clk) begin
        if (reset) begin
            mode_control <= 6'b0;
            colour_select <= 6'b0;
            write_planes <= 4'hf;
            read_plane <= 2'b0;
            border <= 4'b0;
        end else if (io_write) begin
            // Mainboard I/O aliases above 03ffh (TR 1.3).
            case (io_address[9:0])
                10'h3d8: begin
                    mode_control <= io_data[5:0];
                    if (!next_graphics2 || !graphics2) begin
                        write_planes <= 4'hf;
                        read_plane <= 2'b0;
                    end
                    if (next_graphics2 && !graphics2) border <= 4'b0;
                end
                10'h3d9: colour_select <= io_data[5:0];
                10'h3dd: if (graphics2) write_planes <= io_data[3:0];
                10'h3de: if (graphics2) read_plane <= io_data[1:0];
                10'h3df: if (graphics2) border <= io_data[3:0];
                default: begin end
            endcase
        end
    end
endmodule
