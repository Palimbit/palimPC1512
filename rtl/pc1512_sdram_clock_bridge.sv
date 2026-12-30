// SPDX-License-Identifier: GPL-3.0-or-later
`timescale 1ns/1ps
// Related-clock bridge: service clock to SDRAM clock, both from the SAME PLL.
// Held bundles + toggles, one operation pending. This is NOT an asynchronous
// CDC component: both crossings must meet the related-clock setup/hold paths.
module pc1512_sdram_clock_bridge #(
 parameter integer MEMORY_MHZ=96,
 parameter integer INIT_CYCLES=MEMORY_MHZ*200,
 parameter integer REF_INTERVAL=MEMORY_MHZ*7
)(
 input wire clk,memory_clk,cold_reset,
 input wire request,output wire ready,input wire write,
 input wire [22:0] address,input wire [31:0] wdata,input wire [3:0] byte_enable,
 output wire done,output wire [31:0] rdata,output wire initialized,
 output reg [12:0] sd_address,output reg [1:0] sd_bank,
 output reg sd_cs_n,sd_ras_n,sd_cas_n,sd_we_n,sd_cke,
 output reg [1:0] sd_dqm,output reg [15:0] dq_o,output reg dq_oe,input wire [15:0] dq_i
);
 (* altera_attribute="-name SYNCHRONIZER_IDENTIFICATION FORCED" *) reg [1:0] memory_reset_pipe=2'b11;
 always @(posedge memory_clk or posedge cold_reset)
  if(cold_reset)memory_reset_pipe<=2'b11;
  else memory_reset_pipe<={memory_reset_pipe[0],1'b0};
 wire memory_reset=memory_reset_pipe[1];
 reg request_toggle,request_seen,response_toggle,response_seen;
 reg source_busy,memory_busy,source_initialized;
 reg [59:0] request_bundle;
 reg [31:0] response_bundle;
 wire engine_ready,engine_done,engine_initialized;
 wire [31:0] engine_data;
 wire [12:0] raw_address;wire [1:0] raw_bank,raw_dqm;
 wire raw_cs_n,raw_ras_n,raw_cas_n,raw_we_n,raw_cke,raw_oe;
 wire [15:0] raw_data;
 wire engine_request=!memory_busy && request_toggle!=request_seen && !memory_reset;
 // Only READY is service-registered. DONE/data are the held response bundle,
 // sampled by the arbiter's service flops; no fast signal enters its grant
 // selection or the VDU snoop/capture combinational path.
 assign ready=source_initialized && !source_busy && !cold_reset;
 assign done=source_busy && response_toggle!=response_seen && !cold_reset;
 assign initialized=source_initialized && !cold_reset;
 assign rdata=response_bundle;
 always @(posedge clk)begin
  if(cold_reset)begin
   request_toggle<=0;response_seen<=0;source_busy<=0;
   source_initialized<=0;request_bundle<=0;
  end else begin
   source_initialized<=engine_initialized;
   if(request && ready)begin
    request_bundle<={write,address,wdata,byte_enable};
    request_toggle<=!request_toggle;source_busy<=1;
   end
   if(source_busy && response_toggle!=response_seen)begin
    response_seen<=response_toggle;source_busy<=0;
   end
  end
 end
 always @(posedge memory_clk)begin
  if(memory_reset)begin
   request_seen<=0;response_toggle<=0;memory_busy<=0;response_bundle<=0;
  end else begin
   if(engine_request && engine_ready)begin
    request_seen<=request_toggle;memory_busy<=1;
   end
   if(engine_done && memory_busy)begin
    response_bundle<=engine_data;response_toggle<=!response_toggle;memory_busy<=0;
   end
  end
 end
 // A pad pipeline removes command decode/data muxes from the external setup
 // budget. The derived engine waits one extra read clock for this pipeline.
 // Command models use these SAME registered signals, not the raw engine bus.
 always @(posedge memory_clk)begin
  if(memory_reset)begin
   sd_address<=0;sd_bank<=0;sd_dqm<=3;sd_cs_n<=1;
   sd_ras_n<=1;sd_cas_n<=1;sd_we_n<=1;sd_cke<=1;dq_o<=0;dq_oe<=0;
  end else begin
   sd_address<=raw_address;sd_bank<=raw_bank;sd_dqm<=raw_dqm;
   sd_cs_n<=raw_cs_n;sd_ras_n<=raw_ras_n;sd_cas_n<=raw_cas_n;
   sd_we_n<=raw_we_n;sd_cke<=raw_cke;dq_o<=raw_data;dq_oe<=raw_oe;
  end
 end
 pc1512_sdram_engine #(.CLOCK_MHZ(MEMORY_MHZ),.INIT_CYCLES(INIT_CYCLES),.REF_INTERVAL(REF_INTERVAL)) memory_engine(
  .clk(memory_clk),.cold_reset(memory_reset),.request(engine_request),.ready(engine_ready),
  .write(request_bundle[59]),.address(request_bundle[58:36]),
  .wdata(request_bundle[35:4]),.byte_enable(request_bundle[3:0]),
  .done(engine_done),.rdata(engine_data),.initialized(engine_initialized),
  .sd_address(raw_address),.sd_bank(raw_bank),.sd_cs_n(raw_cs_n),.sd_ras_n(raw_ras_n),
  .sd_cas_n(raw_cas_n),.sd_we_n(raw_we_n),.sd_cke(raw_cke),.sd_dqm(raw_dqm),
  .dq_o(raw_data),.dq_oe(raw_oe),.dq_i(dq_i));
`ifndef SYNTHESIS
 // The request bundle must hold while the operation is pending.
 reg [59:0] held_request;
 always @(posedge clk)begin
  if(cold_reset)held_request<=0;
  else begin
   if(request && ready)held_request<={write,address,wdata,byte_enable};
   if(source_busy && request_bundle!==held_request)$fatal(1,"memory bridge request bundle changed");
  end
 end
`endif
endmodule
