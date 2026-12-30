// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 rtzor (Palimbit). See LICENSE.
// The MiSTer audio sum: the gains of pc1512_audio_budget_probe (FM at half
// scale, speaker at +-4096, drive sounds) plus the Sound Blaster DAC at half
// scale, the level of the FM, so a full-scale 8-bit sample is +-16384. Only the
// final signed sum is saturated to 16 bits. dac is the first-order delta-sigma
// bit of that sum.
module pc1512_mister_audio_mix(
 input wire clk,reset,fm_enable,speaker_enable,speaker,
 input wire signed [15:0] fm_sample,sb_sample,
 input wire signed [10:0] drive_sample,
 output wire signed [15:0] mixed,output wire dac
);
 wire signed [17:0] fm_wide={{2{fm_sample[15]}},fm_sample};
 wire signed [17:0] sb_wide={{2{sb_sample[15]}},sb_sample};
 wire signed [17:0] fm_level=fm_enable ? (fm_wide>>>1):18'sd0;
 wire signed [17:0] sb_level=sb_wide>>>1;
 wire signed [17:0] speaker_level=!speaker_enable ? 18'sd0:speaker ? 18'sd4096:-18'sd4096;
 wire signed [17:0] drive_level={drive_sample[10],drive_sample,6'b0};
 wire signed [17:0] sum=fm_level+sb_level+speaker_level+drive_level;
 assign mixed=sum>18'sd32767 ? 16'sh7fff:sum< -18'sd32768 ? 16'sh8000:sum[15:0];
 wire [15:0] unsigned_sample=mixed^16'h8000;
 reg [16:0] accumulator;
 always @(posedge clk)begin
  if(reset)accumulator<=0;
  else accumulator<={1'b0,accumulator[15:0]}+{1'b0,unsigned_sample};
 end
 assign dac=accumulator[16];
endmodule
