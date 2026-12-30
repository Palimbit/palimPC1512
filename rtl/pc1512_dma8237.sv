// SPDX-License-Identifier: GPL-3.0-or-later
// 8237A DMA controller: palim_dma8237 from palimPCPeripherals.
module pc1512_dma8237(
    input wire clk,reset,abort,tick4,
    input wire io_valid,output wire io_ready,input wire io_write,
    input wire [9:0] io_address,input wire [7:0] io_wdata,
    output wire io_rsp_valid,input wire io_rsp_ready,output wire [7:0] io_rdata,output wire io_error,
    input wire [3:0] dreq,input wire eop_n,
    output wire hrq,input wire grant,
    output wire transfer_valid,input wire transfer_ready,
    output wire [19:0] transfer_address,output wire [1:0] transfer_channel,transfer_type,
    input wire transfer_rsp_valid,output wire transfer_rsp_ready,input wire transfer_error,
    output wire busy,output wire [3:0] dack_n,output wire tc_pulse,
    output wire fault,output wire [31:0] transfers,io_operations,
    output wire [63:0] address_probe,count_probe,output wire [3:0] mask_probe,
    output wire [7:0] command_probe
);
 palim_dma8237 peripheral(.*);
endmodule
