// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 rtzor (Palimbit). See LICENSE.
// Reset of a running PC1512 at every clock of a stretch of program that reads,
// writes, uses ports and takes interrupts. The CPU and its 8288 have to stay
// in step until the RESET pin takes both; every write that reaches memory has
// to belong to a write cycle of the CPU and carry its address and data; the
// loader, which works as soon as the machine is held, has to read back what it
// wrote; and the program has to start again from FFFF0h.
// tools/test_reset_stop.py writes guest.svh (the program) and the memory that
// replaces the SDRAM controller. Functional simulation only.
`timescale 1ns/1ps
module pc1512_reset_stop_tb;
 `include "guest.svh"
 localparam integer STEPS=1200;
 reg clk=0;always #5 clk=!clk;
 reg cold=1,warm=0,hold_run=0,option=0;reg irq=0;
 wire run_enable,cpu_reset,initialized,fault;
 reg b_valid=0,b_write=0;reg [10:0] b_index=0;wire b_ready,b_reply;wire [31:0] b_rdata;
 localparam integer HOLD=40;
 `define CPU core.processor.maximum
 `define MEMORY core.vdu
 localparam integer WARM_STEPS=240;
 assign run_enable=!hold_run && !warm;
 wire loader_owns=core.loader_mode;wire files_busy=0;
 function automatic [23:0] byte_address(input [22:0] word,input integer lane);byte_address=24'({word,2'b0}+25'(lane));endfunction
 // Open expansion bus: every request is answered with FFh.
 reg x_reply=0;wire x_valid,x_taken;always @(posedge clk)if(cold)x_reply<=0;else if(x_reply)x_reply<=!x_taken;else x_reply<=x_valid;
 pc1512_cpu_vdu_core #(.OPEN_EXPANSION(1),.EXPANSIONS(1),.COMPACT_EXECUTION_UNIT(`COMPACT),.NDP_SOCKET(`SOCKET)) core(
  .clk(clk),.memory_clk(clk),.cold_reset(cold),.warm_reset(warm),.run_enable(run_enable),.ndp_fitted(1'b0),
  // The two options change as the board does it: held, and the bus idle.
  .memory_640(option_taken),.ems_enable(option_taken),.pic_irq_external({4'b0,irq,3'b0}),.dma_eop_n(1'b1),.fdc_no_drive_b(1'b1),
  .keyboard_external_clock(1'b1),.keyboard_external_data(1'b1),.uart_sin(1'b1),.parallel_ack_n(1'b1),.parallel_error_n(1'b1),
  // No settings file and no time from the board.
  .settings_load(1'b0),.settings_present(1'b0),.settings_ready(1'b0),.settings_rsp_valid(1'b0),.settings_rdata(8'h0),.settings_error(1'b0),
  .time_valid(1'b0),.time_index(3'd0),.time_data(8'h0),
  .x_valid(x_valid),.x_ready(!x_reply),.x_rsp_valid(x_reply),.x_rsp_ready(x_taken),.x_rdata(8'hff),.x_error(1'b0),
  .load_valid(b_valid),.load_write(b_write),.load_ready(b_ready),.load_address({7'h64,b_index}),.load_wdata(rom_word(b_index)),.load_be(4'hf),
  .load_rsp_valid(b_reply),.load_rsp_ready(1'b1),.load_rdata(b_rdata),.initialized(initialized),.cpu_reset(cpu_reset),.fault(fault));
 function automatic bit parity_lane(input [22:0] word,input integer lane);parity_lane=0;endfunction
 reg option_taken=0;always @(posedge clk)if(!run_enable && core.bridge_idle && !core.dma_busy)option_taken<=option;
 task start_files;endtask
 task file_loads;endtask
 integer failures=0,strays[0:7],stopped[0:7],cycle_writes=0,memory_writes=0,cut=0,loads=0,clocks=0,running=0,held=0,first_write=0,base=0,i,k;
 integer starts=0,wrong_starts=0,at_cold=0;
 reg first=0;integer trace_from=2000000000;initial void'($value$plusargs("bus=%d",trace_from));
 task automatic fail(input string text);begin failures++;if(failures<12)$display("FAIL clock %0d: %s",clocks,text);end endtask

 // Every write that reaches memory: its address says which data it must carry.
 function automatic bit allowed(input [23:0] a,input [7:0] d);
  reg [15:0] w;
  begin
   w=a[15:0]&16'hfffe;w=w^16'h5a5a;
   if(a>=24'h1000 && a<24'h2000)allowed=d==(a[0] ? w[15:8]:w[7:0]);
   else if(a>=24'h2c && a<24'h30)allowed=d==VECTOR[a[1:0]*8+:8];
   else if(a>=24'h5c0 && a<24'h600)allowed=1;
   else if(a==24'h90010 || a==24'h90011)allowed=d==(a[0] ? 8'ha5:8'h5a);
   else allowed=0;
  end
 endfunction
 always @(posedge clk)if(`MEMORY.accepted && `MEMORY.accepted_write)begin
  if(loader_owns)begin if(!files_busy && `MEMORY.accepted_word!=={12'h064,b_index})fail("loader write at another address");end
  else begin
   memory_writes++;
   if(memory_writes>cycle_writes)begin fail("memory write without a CPU write cycle");memory_writes=cycle_writes;end
   for(k=0;k<4;k++)if(`MEMORY.accepted_mask[k] && !parity_lane(`MEMORY.accepted_word,k) && !allowed(byte_address(`MEMORY.accepted_word,k),`MEMORY.accepted_data[k*8+:8]))
    fail($sformatf("write of %h at %h",`MEMORY.accepted_data[k*8+:8],byte_address(`MEMORY.accepted_word,k)));
  end
 end

 // The CPU against its 8288, on the clock edge between their steps.
 wire strobe=!(`CPU.mrdc_n && `CPU.amwc_n && `CPU.iorc_n && `CPU.aiowc_n && `CPU.inta_n);
 reg last_stray=0;
 always @(negedge `CPU.clk)begin
  if(!`CPU.reset && `CPU.active && `CPU.phase!=`CPU.controller_phase)begin if(!last_stray)strays[`CPU.controller.command]++;last_stray<=1;end
  else last_stray<=0;
 end
 always @(posedge `CPU.clk)begin
  #1;
  if(!`CPU.reset && `CPU.phase==1)begin
   if(`CPU.bus_kind==2)cycle_writes++;
   if(clocks>=trace_from && clocks<trace_from+6000)$fwrite(32'h80000002,"%0d step %0d kind %0d %h data %h\n",clocks,i,`CPU.bus_kind,`CPU.bus_address,`CPU.bus_data);
   if(first)begin first=0;starts++;if(`CPU.bus_kind!=0 || `CPU.bus_address!=20'hffff0)begin wrong_starts++;fail("the program does not start at FFFF0h");end end
  end
 end
 always @(posedge clk)begin
  #1 clocks++;
  if(cpu_reset)running=0;else running++; // clocks of the program
  if(run_enable && initialized)held=0;else held++;
  if(cold && at_cold>1 && !cpu_reset)fail("the CPU is out of reset in a cold reset");
  at_cold=cold ? at_cold+1:0;
  if(held>24 && !cpu_reset)fail("the CPU is out of reset while the machine is held");
  if(cpu_reset && strobe)fail("a command in reset");
  if(cpu_reset)first=1;
  irq=base!=0 && running>base && ((running-base)%400)<200;
 end

 // What the CPU was doing when the machine was stopped: 0 code read, 1 memory
 // read, 2 memory write, 3 port read, 4 port write, 5 INTA, 7 nothing.
 task automatic note;
  if(`CPU.phase!=0 && `CPU.phase!=5)begin stopped[`CPU.bus_kind]++;if(`CPU.bus_kind==2)cut++;end
  else if(`CPU.launch_valid)stopped[`CPU.launch_kind]++;else stopped[7]++;
 endtask
 // The loader takes the memory as soon as it is offered.
 task automatic load_words(input integer from);
  integer n;
  for(n=0;n<8;n++)begin
   b_index=11'(from+(n&3)*37);b_write=n<4;b_valid=1;
   do @(negedge clk);while(!b_ready);
   @(posedge clk);#1 b_valid=0;
   do @(negedge clk);while(!b_reply);
   if(!b_write && b_rdata!==rom_word(b_index))fail($sformatf("loader reads %h for %h",b_rdata,rom_word(b_index)));
   @(posedge clk);#1 loads++;
  end
 endtask
 task automatic wait_running(input integer count);
  while(running<count)@(posedge clk);
  #2;
 endtask
 initial begin
  for(i=0;i<8;i++)begin strays[i]=0;stopped[i]=0;end
  repeat(20)@(posedge clk);#2 cold=0;
  start_files();
  // Clocks from the start of the program to its first data write.
  while(cycle_writes<4)@(posedge clk);
  base=running;
  $display("program loop from clock %0d of the program",base);
  // 1: the machine is held (menu Reset of the SiDi, a ROM load).
  for(i=0;i<STEPS;i++)begin
   wait_running(base+i);
   if(!`CPU.reset)note();
   hold_run=1;repeat(i%9)@(posedge clk);#2;
   if(!$test$plusargs("same"))option=i[0];if(!$test$plusargs("quiet"))load_words(i&1023);
   while(held<HOLD)@(posedge clk);
   #2 hold_run=0;
   if(fault)begin fail("fault");i=STEPS;end
  end
  $display("held: cycles in course code %0d read %0d write %0d in %0d out %0d inta %0d none %0d",stopped[0],stopped[1],stopped[2],stopped[3],stopped[4],stopped[5],stopped[7]);
  if(stopped[0]==0 || stopped[1]==0 || stopped[2]==0 || stopped[3]==0 || stopped[4]==0 || stopped[5]==0)fail("a kind of cycle was never interrupted");
  // 2: the warm reset, together with the hold.
  for(i=0;i<WARM_STEPS;i++)begin wait_running(base+380+i);warm=1;repeat(12)@(posedge clk);#2 warm=0;while(running>12)@(posedge clk);end
  // 3: a ROM file arrives at the running machine.
  file_loads();
  // 4: a cold reset of the running machine; it comes back with run_enable high.
  for(i=0;i<60;i++)begin wait_running(base+350+i*3);cold=1;repeat(8+i%5)@(posedge clk);#2 cold=0;while(initialized)@(posedge clk);end
  wait_running(base+2000);
  $display("starts %0d, CPU writes %0d, memory writes %0d, stopped inside a write %0d, loader words %0d",starts,cycle_writes,memory_writes,cut,loads);
  $display("8288 cycles without the CPU: code %0d read %0d write %0d in %0d out %0d inta %0d",strays[4],strays[5],strays[6],strays[1],strays[2],strays[0]);
  if(strays[4]+strays[5]+strays[6]+strays[1]+strays[2]+strays[0]!=0)failures++;
  if(fault)fail("fault");
  if(starts<STEPS+WARM_STEPS+60)fail("too few starts");
  if(failures!=0)$display("FAILED");else $display("PASS");
  $finish;
 end
 always @(posedge clk)if($test$plusargs("trace") && clocks%50000==0)
  $fwrite(32'h80000002,"clock %0d step %0d running %0d held %0d run %0d reset %0d writes %0d\n",clocks,i,running,held,run_enable,cpu_reset,cycle_writes);
 initial begin #1000000000 $display("FAILED timeout, clock %0d step %0d",clocks,i);$finish;end
endmodule
