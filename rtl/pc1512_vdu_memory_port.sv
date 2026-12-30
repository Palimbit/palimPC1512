// SPDX-License-Identifier: GPL-3.0-or-later
`timescale 1ns/1ps
// Byte CPU aperture -> shared physical I/R/G/B storage (TR figure 1.3).
// Mapping is snapshotted at CPU acceptance, before any SDRAM arbitration.
module pc1512_vdu_memory_port #(parameter [22:0] VRAM_BASE=23'h080000)(
    input wire clk,cold_reset,vdu_reset,
    input wire graphics,input wire [3:0] write_planes,input wire [1:0] read_plane,
    input wire cpu_valid,output wire cpu_ready,input wire cpu_write,
    input wire [19:0] cpu_address,input wire [7:0] cpu_wdata,
    output wire cpu_rsp_valid,input wire cpu_rsp_ready,
    output reg [7:0] cpu_rdata,output reg cpu_error,
    output wire mem_valid,input wire mem_ready,output reg mem_write,
    output reg [22:0] mem_address,output reg [31:0] mem_wdata,
    output reg [3:0] mem_byte_enable,
    input wire mem_rsp_valid,output wire mem_rsp_ready,input wire [31:0] mem_rdata
);
    localparam [1:0] IDLE=0,COMMAND=1,RESPONSE=2,OUTPUT=3;
    reg [1:0] state,lane;
    reg discard;
    assign cpu_ready=state==IDLE && !cold_reset && !vdu_reset;
    assign cpu_rsp_valid=state==OUTPUT && !cold_reset && !vdu_reset;
    assign mem_valid=state==COMMAND && !cold_reset && !vdu_reset;
    assign mem_rsp_ready=state==RESPONSE && !cold_reset;
    always @(posedge clk) begin
        if(cold_reset) begin
            state<=IDLE;lane<=0;discard<=0;cpu_rdata<=0;cpu_error<=0;
            mem_address<=0;mem_write<=0;mem_wdata<=0;mem_byte_enable<=0;
        end else if(vdu_reset) begin
            // Cancel unsent work; drain, rather than abort, an accepted BL2.
            cpu_error<=0;
            if(state==RESPONSE && !mem_rsp_valid) begin discard<=1;end
            else begin state<=IDLE;discard<=0;end
        end else case(state)
            IDLE: if(cpu_valid) begin
                discard<=0;cpu_error<=0;mem_write<=cpu_write;
                mem_wdata<={4{cpu_wdata}};
                if(cpu_address[19:14]!=6'h2e) begin
                    cpu_error<=1;cpu_rdata<=8'hff;state<=OUTPUT;
                end else begin
                    if(graphics) begin
                        mem_address<=VRAM_BASE+{9'b0,cpu_address[13:0]};
                        mem_byte_enable<={write_planes[0],write_planes[1],write_planes[2],write_planes[3]};
                        lane<=2'd3-read_plane;
                    end else begin
                        mem_address<=VRAM_BASE+{11'b0,cpu_address[13:2]};
                        mem_byte_enable<=4'b0001 << cpu_address[1:0];
                        lane<=cpu_address[1:0];
                    end
                    state<=COMMAND;
                end
            end
            COMMAND: if(mem_ready) state<=RESPONSE;
            RESPONSE: if(mem_rsp_valid) begin
                if(discard) begin state<=IDLE;discard<=0;end
                else begin
                    cpu_rdata<=mem_write ? 8'b0 : mem_rdata[lane*8 +:8];
                    state<=OUTPUT;
                end
            end
            OUTPUT: if(cpu_rsp_ready) state<=IDLE;
            default: state<=IDLE;
        endcase
    end
endmodule
