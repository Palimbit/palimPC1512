// SPDX-License-Identifier: GPL-3.0-or-later
// CPU bus adapter: pc1512_cpu_bus48 with two posted RAM writes and a code
// read-ahead in front of the memory port.
module pc1512_posted_cpu_bus48 #(parameter OPEN_EXPANSION=1,parameter OPTION_ROM=0,parameter PACK_SYSTEM_WORDS=1,parameter READ_BUFFER=1,parameter VIDEO_MIN_SERVICE=300)(
    input wire amwc_n,video_fast,
    input wire option_rom_enable,ram_640,
    input wire ems_enable,input wire [31:0] ems_pages,
    input wire clk,cold_reset,abort,
    input wire [2:0] bus_status,input wire invalidate_memory,
    input wire ale,input wire [15:0] ad_out,input wire [3:0] a_out,
    input wire bhe_n,mrdc_n,mwtc_n,iorc_n,iowc_n,inta_n,
    output wire ready,output wire [15:0] ad_in,
    output wire idle,output wire fault,output wire [19:0] fault_address,
    output wire v_valid,input wire v_ready,output wire v_write,
    output wire [19:0] v_address,output wire [7:0] v_wdata,
    input wire v_rsp_valid,output wire v_rsp_ready,input wire [7:0] v_rdata,input wire v_error,
    output wire io_write,io_read,output wire [15:0] io_address,output wire [7:0] io_wdata,
    input wire io_read_valid,input wire [7:0] io_rdata,
    output wire m_valid,input wire m_ready,output wire m_write,
    output wire [22:0] m_address,output wire [31:0] m_wdata,output wire [3:0] m_be,
    input wire m_rsp_valid,output wire m_rsp_ready,input wire [31:0] m_rdata,
    output wire x_valid,input wire x_ready,output wire x_write,
    output wire [15:0] x_address,output wire [7:0] x_wdata,
    input wire x_rsp_valid,output wire x_rsp_ready,input wire [7:0] x_rdata,input wire x_error,
    output wire a_valid,input wire a_ready,input wire a_rsp_valid,output wire a_rsp_ready,
    input wire [7:0] a_rdata,input wire a_error,output wire inta_end,
    output wire [31:0] cycles_completed,bytes_completed,io_pulses,
    output wire [3:0] state_probe
);

 wire ahead_d_valid,ahead_d_ready,ahead_d_write,ahead_d_rsp_valid,ahead_d_rsp_ready;
 /* verilator lint_off UNUSEDSIGNAL */ wire [22:0] ahead_d_address;wire [31:0] ahead_d_wdata,ahead_d_rdata;wire [3:0] ahead_d_be; /* verilator lint_on UNUSEDSIGNAL */
 wire ahead_busy,ahead_seed_valid,ahead_fill_valid;
 wire [19:0] ahead_seed_address,ahead_fill_address;wire [31:0] ahead_fill_data;
 pc1512_code_read_ahead read_ahead(
  .clk(clk),.cold_reset(cold_reset),.abort(abort),.ram_640(ram_640),.invalidate(invalidate_memory),
  .store_event(ale && !last_ale && bus_status==6),
  .code_ale(ale && !last_ale && bus_status==4),.code_address({a_out,ad_out}),
  .seed_valid(ahead_seed_valid),.seed_address(ahead_seed_address),
  .d_valid(ahead_d_valid),.d_ready(ahead_d_ready),.d_write(ahead_d_write),.d_address(ahead_d_address),.d_wdata(ahead_d_wdata),.d_be(ahead_d_be),
  .d_rsp_valid(ahead_d_rsp_valid),.d_rsp_ready(ahead_d_rsp_ready),.d_rdata(ahead_d_rdata),
  .m_valid(m_valid),.m_ready(m_ready),.m_write(m_write),.m_address(m_address),.m_wdata(m_wdata),.m_be(m_be),
  .m_rsp_valid(m_rsp_valid),.m_rsp_ready(m_rsp_ready),.m_rdata(m_rdata),
  .fill_valid(ahead_fill_valid),.fill_address(ahead_fill_address),.fill_data(ahead_fill_data),.busy(ahead_busy));
 wire l_ready,l_idle,l_mvalid,l_mwrite,l_mrspready;
 wire [22:0] l_maddress;wire [31:0] l_mdata;wire [3:0] l_mbe;
 wire [31:0] l_cycles,l_bytes;
 /* verilator lint_off UNUSEDSIGNAL */ wire q_empty,q_ready,q_valid,q_rsp_ready;wire [1:0] q_count; /* verilator lint_on UNUSEDSIGNAL */
 wire [22:0] q_address;wire [31:0] q_data;wire [3:0] q_be;
 /* verilator lint_off UNUSEDSIGNAL */ reg last_ale,posting,captured,reserved;reg [19:0] address; /* verilator lint_on UNUSEDSIGNAL */
 reg [1:0] lanes;reg [31:0] posted_cycles,posted_bytes;
 wire [19:0] pins={a_out,ad_out};
 wire candidate=PACK_SYSTEM_WORDS && bus_status==6 && (pins<20'h80000 || (ram_640 && pins<20'ha0000));
 wire capture=posting && !captured && !amwc_n && !abort && !cold_reset;
 wire take=capture && q_ready;
 reg outstanding,queue_owner;
 wire allow_legacy=q_empty && !posting;
 pc1512_cpu_bus48 #(.OPEN_EXPANSION(OPEN_EXPANSION),.OPTION_ROM(OPTION_ROM),.PACK_SYSTEM_WORDS(PACK_SYSTEM_WORDS),.READ_BUFFER(READ_BUFFER),.VIDEO_MIN_SERVICE(VIDEO_MIN_SERVICE)) legacy(
  .ahead_fill_valid(ahead_fill_valid),.ahead_fill_address(ahead_fill_address),.ahead_fill_data(ahead_fill_data),
  .ahead_seed_valid(ahead_seed_valid),.ahead_seed_address(ahead_seed_address),
  .ready(l_ready),.idle(l_idle),.cycles_completed(l_cycles),.bytes_completed(l_bytes),
  .mrdc_n(allow_legacy ? mrdc_n:1'b1),.mwtc_n(allow_legacy ? mwtc_n:1'b1),
  .iorc_n(allow_legacy ? iorc_n:1'b1),.iowc_n(allow_legacy ? iowc_n:1'b1),.inta_n(allow_legacy ? inta_n:1'b1),
  .m_valid(l_mvalid),.m_ready(ahead_d_ready && !outstanding && !q_valid),.m_write(l_mwrite),.m_address(l_maddress),.m_wdata(l_mdata),.m_be(l_mbe),
  .m_rsp_valid(ahead_d_rsp_valid && outstanding && !queue_owner),.m_rsp_ready(l_mrspready),.*);
 pc1512_posted_writes writes(.clk(clk),.cold_reset(cold_reset),.inhibit(abort),
  .req_valid(capture),.req_ready(q_ready),.req_address({5'b0,address[19:2]}),.req_data({2{ad_out}}),.req_be({2'b0,lanes}<<(address[1]*2)),
  .m_valid(q_valid),.m_ready(ahead_d_ready && !outstanding),.m_address(q_address),.m_data(q_data),.m_be(q_be),
  .m_rsp_valid(ahead_d_rsp_valid && outstanding && queue_owner),.m_rsp_ready(q_rsp_ready),.empty(q_empty),.occupancy(q_count));
 assign ahead_d_valid=!outstanding && (q_valid || l_mvalid);
 assign ahead_d_write=q_valid ? 1'b1:l_mwrite;
 assign ahead_d_address=q_valid ? q_address:l_maddress;
 assign ahead_d_wdata=q_valid ? q_data:l_mdata;
 assign ahead_d_be=q_valid ? q_be:l_mbe;
 assign ahead_d_rsp_ready=outstanding && (queue_owner ? q_rsp_ready:l_mrspready);
 assign ready=!abort && !cold_reset && (posting ? (captured || reserved):(q_empty && l_ready));
 assign idle=l_idle && q_empty && !posting && !outstanding && !ahead_busy;
 assign cycles_completed=l_cycles+posted_cycles;assign bytes_completed=l_bytes+posted_bytes;
 always @(posedge clk)begin
  if(cold_reset)begin last_ale<=0;posting<=0;captured<=0;reserved<=0;address<=0;lanes<=0;posted_cycles<=0;posted_bytes<=0;outstanding<=0;queue_owner<=0;end
  else begin
   last_ale<=ale;
   if(ahead_d_valid && ahead_d_ready)begin outstanding<=1;queue_owner<=q_valid;end
   if(ahead_d_rsp_valid && ahead_d_rsp_ready)outstanding<=0;
   if(ale && !last_ale)begin posting<=candidate;captured<=0;reserved<=candidate && q_ready;address<=pins;lanes<={!bhe_n,!ad_out[0]};end
   // Only this CPU transaction can push. Once free, its credit cannot be
   // consumed by another writer; draining can only increase free capacity.
   if(posting && !captured && !reserved && q_ready && !abort)reserved<=1;
   if(take)begin reserved<=0;captured<=1;posted_cycles<=posted_cycles+1'b1;posted_bytes<=posted_bytes+lanes[0]+lanes[1];end
   if(posting && captured && amwc_n && mwtc_n)begin posting<=0;captured<=0;reserved<=0;end
   if(abort)begin posting<=0;captured<=0;reserved<=0;end
  end
 end

`ifndef SYNTHESIS
 always @(posedge clk)if(!cold_reset && !abort)begin
  if(posting && reserved && !captured && !q_ready)$fatal(1,"reserved write credit lost");
 end
`endif
endmodule
