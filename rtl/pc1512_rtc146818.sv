// SPDX-License-Identifier: GPL-3.0-or-later
// HD146818 real-time clock from palimPCPeripherals, clocked at 32768 Hz.
// Battery state is initialized at FPGA configuration, not by system reset.
module pc1512_rtc146818(
 input wire clk,bus_reset,system_reset,tick32768,power_good,
 input wire seed_preserve_calendar,output wire [7:0] drive_config,config_checksum,
 input wire seed_valid,output wire seed_ready,input wire [5:0] seed_address,input wire [7:0] seed_data,output reg [7:0] image_data,
 input wire valid,output wire ready,input wire write,address,input wire [7:0] wdata,
 output reg rsp_valid,input wire rsp_ready,output wire [7:0] rdata,output reg error,
 output wire irq,uip,sqw,output reg [31:0] operations,updates,
 output wire [5:0] index_probe,output wire [14:0] phase_probe
);

 // The PC1512 keeps its drive configuration at NVR 35 and the checksum at 63.
 // The nv_config_pair output is not used on this machine.
 palim_rtc146818 peripheral(.*,.nv_config_pair());
endmodule
