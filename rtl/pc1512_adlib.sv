// SPDX-License-Identifier: GPL-3.0-or-later
// Bus and clock-enable adapter around the unmodified JTOPL2 (jtopl).
module pc1512_adlib(
 input wire clk,reset,enabled,
 input wire valid,output wire ready,input wire write,address,input wire [7:0] wdata,
 output reg rsp_valid,input wire rsp_ready,output reg [7:0] rdata,
 output wire signed [15:0] sample,output wire sample_valid,
 output wire cen_probe,write_probe,reset_probe
);
 // 48MHz *105/1408 = 315MHz/88, the nominal NTSC-derived OPL2 clock.
 reg [10:0] phase;wire [11:0] next_phase={1'b0,phase}+12'd105;
 wire cen=next_phase>=1408;
 // The slot registers of the chip are shift registers of 18 stages that step
 // once every four enables: 72 enables clear them all. Reset is held for 80.
 reg [6:0] reset_count;wire reset_done=reset_count[6] && reset_count[4];
 wire opl_reset=reset || !enabled || !reset_done;
 reg pending,latched_address;reg [7:0] latched_data;
 /* verilator lint_off UNUSEDSIGNAL */ wire [7:0] status;wire irq_n; /* verilator lint_on UNUSEDSIGNAL */
 wire opl_write=pending && cen && !opl_reset;
 assign ready=!rsp_valid && !pending && !reset && (!enabled || reset_done);
 assign cen_probe=cen;assign write_probe=opl_write;assign reset_probe=opl_reset;
 jtopl2 fm(.clk(clk),.rst(opl_reset),.cen(cen),.din(latched_data),.addr(latched_address),
  .cs_n(!opl_write),.wr_n(!opl_write),.dout(status),.irq_n(irq_n),.snd(sample),.sample(sample_valid));
 always @(posedge clk)begin
  if(reset)begin phase<=0;reset_count<=0;pending<=0;latched_address<=0;latched_data<=0;rsp_valid<=0;rdata<=0;end
  else begin
   phase<=cen ? 11'(next_phase-1408):next_phase[10:0];
   if(!enabled)reset_count<=0;else if(cen && !reset_done)reset_count<=reset_count+1'b1;
   if(rsp_valid && rsp_ready)rsp_valid<=0;
   if(valid && ready)begin
    if(write && enabled)begin pending<=1;latched_address<=address;latched_data<=wdata;end
    else begin rsp_valid<=1;rdata<=enabled ? status:8'hff;end
   end
   if(pending && (opl_write || !enabled))begin pending<=0;rsp_valid<=1;rdata<=0;end
  end
 end
endmodule
