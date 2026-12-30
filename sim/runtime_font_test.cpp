// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 PC1512 FPGA contributors / Palimbit.
#include "Vpc1512_runtime_font.h"
#include "verilated.h"
#include <cstdint>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <vector>

unsigned checks=0;
void check(bool v,const char* why){++checks;if(!v)throw std::runtime_error(why);}
struct Lab {
 VerilatedContext ctx;Vpc1512_runtime_font d{&ctx};
 Lab(){d.fetch=1;}
 void tick(){d.clk=1;d.eval();ctx.timeInc(10);d.clk=0;d.eval();ctx.timeInc(10);}
 void idle(unsigned n=1){while(n--)tick();}
 void reset(){d.load_start=d.load_finish=d.load_abort=d.load_valid=0;d.reset=1;idle(3);d.reset=0;idle();}
 void begin(){d.load_start=1;tick();d.load_start=0;check(!d.ready && d.busy,"start did not invalidate font");}
 void byte(unsigned a,unsigned value,bool wide=false){d.load_valid=1;d.load_wide=wide;d.load_address=a;d.load_data=value;tick();d.load_valid=0;}
 void finish(){d.load_finish=1;tick();d.load_finish=0;for(unsigned i=0;i<13000&&d.busy;i++)tick();check(!d.busy,"verification timeout");}
 void upload(const std::vector<uint8_t>& data,bool wide){begin();for(unsigned a=0;a<data.size();a+=wide?2:1){byte(a,data[a]|(wide?unsigned(data[a+1])<<8:0),wide);if((a&63)==5)idle(3);}finish();}
 void pixels(const std::vector<uint8_t>& data){
  check(d.ready && !d.error,"complete font rejected or BRAM CRC mismatch");
  // The rising edge takes the address; bits are valid before the next one.
  for(unsigned a=0;a<8192;a++){
   d.quadrant=a>>11;d.character=(a>>3)&255;d.row=a&7;d.clk=1;d.eval();
   ctx.timeInc(10);d.clk=0;d.eval();ctx.timeInc(10);
   check(d.bits==data[a],"glyph quadrant/character/row, lane or latency differs");
  }
 }
};
std::vector<uint8_t> pattern(unsigned salt){std::vector<uint8_t> x(8192);for(unsigned i=0;i<x.size();i++)x[i]=(i*73)^(i>>3)^(i>>9)^salt;return x;}
int main(int argc,char**argv){try{
 Verilated::commandArgs(argc,argv);Lab l;l.reset();check(!l.d.ready && !l.d.busy && !l.d.bits,"cold font was visible");
 auto a=pattern(0x29),b=pattern(0xd3);l.upload(a,false);l.pixels(a);l.upload(b,true);l.pixels(b);
 for(unsigned size:{0u,1u,8191u,8193u}){l.reset();l.begin();for(unsigned i=0;i<size;i++)l.byte(i,a[i&8191]);l.finish();check(l.d.error&&!l.d.ready&&!l.d.bits,"wrong-sized font accepted");}
 for(unsigned bad_address:{1u,8192u,0x100000u}){l.reset();l.begin();l.byte(bad_address,0x52);l.finish();check(l.d.error&&!l.d.ready,"out-of-sequence/high address accepted");}
 l.reset();l.begin();l.byte(0,0x1234,true);l.byte(1,0x5678,true);l.finish();check(l.d.error&&!l.d.ready,"odd wide transfer accepted");
 l.reset();l.begin();l.byte(0,0x23);l.d.load_abort=1;l.tick();l.d.load_abort=0;check(l.d.error&&!l.d.ready&&!l.d.busy,"abort accepted");
 l.upload(a,false);l.pixels(a);l.reset();check(!l.d.ready&&!l.d.bits,"cold reset retained validity");
 l.begin();l.byte(0,0x79);l.begin();for(unsigned i=0;i<b.size();i++)l.byte(i,b[i]);l.finish();l.pixels(b);
 if(argc==2){std::ifstream f(argv[1],std::ios::binary);std::vector<uint8_t> raw((std::istreambuf_iterator<char>(f)),{});check(raw.size()==8192,"external data input size");l.upload(raw,true);l.pixels(raw);}
 std::cout<<"PASS runtime font: "<<checks<<" checks, both widths, four banks, protocol failures and rising-edge glyph read\n";return 0;
 }catch(const std::exception&e){std::cerr<<"FAIL runtime font: "<<e.what()<<"\n";return 1;}}
