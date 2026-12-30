// SPDX-License-Identifier: GPL-3.0-or-later
// Preserve all existing source gains; saturate only the final signed sum.
module pc1512_audio_budget_probe(
 input wire clk,reset,fm_enable,speaker_enable,speaker,
 input wire signed [15:0] fm_sample,
 input wire signed [10:0] drive_sample,
 output wire signed [15:0] mixed_probe,output wire dac
);
 wire signed [17:0] fm_wide={{2{fm_sample[15]}},fm_sample};
 wire signed [17:0] fm_level=fm_enable ? (fm_wide>>>1):18'sd0;
 wire signed [17:0] speaker_level=!speaker_enable ? 18'sd0:speaker ? 18'sd4096:-18'sd4096;
 wire signed [17:0] drive_level={drive_sample[10],drive_sample,6'b0};
 wire signed [17:0] mixed=fm_level+speaker_level+drive_level;
 assign mixed_probe=mixed>18'sd32767 ? 16'sh7fff:mixed< -18'sd32768 ? 16'sh8000:mixed[15:0];
 wire [15:0] unsigned_sample=mixed_probe^16'h8000;
 reg [16:0] accumulator;
 always @(posedge clk)begin
  if(reset)accumulator<=0;
  else accumulator<={1'b0,accumulator[15:0]}+{1'b0,unsigned_sample};
 end
 assign dac=accumulator[16];
endmodule
