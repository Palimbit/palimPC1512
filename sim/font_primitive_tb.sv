// SPDX-License-Identifier: GPL-3.0-or-later
// Compare the actual installed vendor RAM model with the byte/edge contract.
`timescale 1ns/1ps
module font_primitive_tb;
 reg clk=0,reset=1;
 always #10 clk=~clk;
 reg load_start=0,load_finish=0,load_abort=0,load_valid=0,load_wide=0;
 reg [26:0] load_address=0;reg [15:0] load_data=0;
 wire ready,busy,error;
 reg fetch=1;reg [1:0] quadrant=0;reg [7:0] character=0;reg [2:0] row=0;wire [7:0] bits;
 pc1512_runtime_font dut(.*);
 function automatic [7:0] datum(input integer a);
  datum=8'((a*73)^(a>>3)^(a>>9)^8'h29);
 endfunction
 task automatic cycle;@(negedge clk);#1;endtask
 initial begin
  repeat(3)cycle();reset=0;cycle();
  if(ready || bits!==0)$fatal(1,"unloaded character data visible");
  for(integer wide=0;wide<2;wide=wide+1)begin
   load_wide=1'(wide);load_start=1;cycle();load_start=0;
   for(integer a=0;a<8192;a=a+(wide?2:1))begin
    load_address=27'(a);load_data={datum(a+1),datum(a)};load_valid=1;cycle();load_valid=0;
   end
   load_finish=1;cycle();load_finish=0;
   for(integer t=0;t<14000 && busy;t=t+1)cycle();
   if(busy || !ready || error)$fatal(1,"vendor RAM readback/CRC/port latency differs");
   for(integer a=0;a<8192;a=a+1)begin
    quadrant=2'(a>>11);character=8'(a>>3);row=3'(a);cycle();
    if(bits!==datum(a))$fatal(1,"vendor glyph byte/edge differs at %0d: %h expected %h",a,bits,datum(a));
   end
  end
  $display("PASS installed RAM model: 16384 glyph checks, both widths and rising-edge contract");$finish;
 end
 initial begin #5000000;$fatal(1,"vendor RAM test timeout");end
endmodule
