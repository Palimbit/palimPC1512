// SPDX-License-Identifier: GPL-3.0-or-later
`timescale 1ns/1ps
// Accepted I/O pulses, not raw /IOR or an asynchronous light-pen pin.
// R16/R17 position capture lives in the raster; pipeline combines its latch with strobes and software set/clear.
module pc1512_vdu_status(
    input wire clk,reset,io_read,io_write,
    /* verilator lint_off UNUSEDSIGNAL */ input wire [15:0] io_address, /* verilator lint_on UNUSEDSIGNAL */
    input wire frame_flyback,lightpen_switch_off,lightpen_pulse,
    output wire io_read_valid,output wire [7:0] io_rdata,
    output reg lightpen_latched=0
);
    // Deterministic FPGA initial latch value is policy, not a hardware fact:
    // TR1 says undefined at power-up and unaffected by system reset.
    reg toggle=0;
    assign io_read_valid=!reset && io_read && !io_write && io_address[9:0]==10'h3da;
    // Return the pre-acceptance bit, then toggle once at the accepted edge.
    // The electrical phase of the toggle is not documented.
    assign io_rdata=io_read_valid ? {4'b0,frame_flyback,lightpen_switch_off,lightpen_latched,toggle} : 8'b0;
    always @(posedge clk) begin
        if(reset) toggle<=0;
        else if(io_read_valid) toggle<=!toggle;
        // System reset does not clear this latch. Ignore reset-time I/O pulses;
        // a synchronized external event may still set the independent latch.
        if(!reset && io_write && io_address[9:0]==10'h3db) lightpen_latched<=0;
        else if(lightpen_pulse || (!reset && io_write && io_address[9:0]==10'h3dc)) lightpen_latched<=1;
    end
endmodule
