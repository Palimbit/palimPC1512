// SPDX-License-Identifier: GPL-3.0-or-later
// Word-granular read cache: write-through backing store, invalidate on store.
// Tags and valid bits live in BRAM; no thousands-of-flops reset bitmap.
// During a whole-cache scrub the caller falls back to the backing store.
module pc1512_read_buffer_bram #(parameter integer INDEX_BITS=11)(
 input wire clk,reset,invalidate,
 /* verilator lint_off UNUSEDSIGNAL */ input wire lookup_valid,input wire [19:0] lookup_address, /* verilator lint_on UNUSEDSIGNAL */
 output wire raw_match,output reg response_valid,output wire hit,output wire [31:0] response_data,
 /* verilator lint_off UNUSEDSIGNAL */ input wire fill_valid,input wire [19:0] fill_address,input wire [31:0] fill_data, /* verilator lint_on UNUSEDSIGNAL */
 /* verilator lint_off UNUSEDSIGNAL */ input wire store_valid,input wire [19:0] store_address, /* verilator lint_on UNUSEDSIGNAL */
 output reg flush_busy
);
 localparam integer TAG_BITS=18-INDEX_BITS;
 localparam integer WORDS=1<<INDEX_BITS;
 (* ramstyle="M9K" *) reg [31:0] words[0:WORDS-1];
 (* ramstyle="M9K" *) reg [TAG_BITS:0] tags[0:WORDS-1];
 reg [31:0] data_q;reg [TAG_BITS:0] tag_q;
 reg [TAG_BITS-1:0] expected_tag;
 reg [INDEX_BITS-1:0] scrub,selected_index;
 wire [INDEX_BITS-1:0] li=lookup_address[INDEX_BITS+1:2];
 wire [INDEX_BITS-1:0] fi=fill_address[INDEX_BITS+1:2];
 wire [INDEX_BITS-1:0] si=store_address[INDEX_BITS+1:2];
 always @(posedge clk)begin
  if(lookup_valid)begin data_q<=words[li];tag_q<=tags[li];end
  if(!reset)begin
   if(flush_busy)tags[scrub]<=0;
   else if(!invalidate)begin
    if(store_valid)tags[si]<=0;
    else if(fill_valid)tags[fi]<={1'b1,fill_address[19:INDEX_BITS+2]};
   end
   if(!flush_busy && !invalidate && fill_valid && !store_valid)words[fi]<=fill_data;
  end
 end
 always @(posedge clk)begin
  if(reset || invalidate)begin
   flush_busy<=1;scrub<=0;response_valid<=0;expected_tag<=0;selected_index<=0;
  end else begin
   if(flush_busy)begin
    scrub<=scrub+1'b1;
    if(&scrub)flush_busy<=0;
   end
   response_valid<=lookup_valid && !flush_busy;
   if(lookup_valid)begin expected_tag<=lookup_address[19:INDEX_BITS+2];selected_index<=li;end
  end
 end
 assign raw_match=response_valid && tag_q[TAG_BITS] && tag_q[TAG_BITS-1:0]==expected_tag && !reset;
 assign hit=response_valid && tag_q[TAG_BITS] && tag_q[TAG_BITS-1:0]==expected_tag &&
  !reset && !invalidate && !flush_busy && !(store_valid && si==selected_index);
 assign response_data=data_q;
`ifndef SYNTHESIS
 initial if(INDEX_BITS<4 || INDEX_BITS>12)$fatal(1,"unsupported cache size");
 always @(posedge clk)if(!reset && !invalidate && !flush_busy)begin
  if(fill_valid && store_valid)$fatal(1,"cache fill/store write-port conflict");
  if(lookup_valid && (fill_valid && li==fi || store_valid && li==si))
   $fatal(1,"cache read/write same-index collision");
 end
`endif
endmodule
