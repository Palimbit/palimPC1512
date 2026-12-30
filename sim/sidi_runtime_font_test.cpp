// SPDX-License-Identifier: GPL-3.0-or-later
// Reuse the common-bank bus model; execute a separate font scenario.
#define main common_management_regression_main
#include "sidi_manager_lab_test.cpp"
#undef main

static void raw_reset(Lab&l){l.d.reset=1;l.tick(12);l.d.reset=0;l.tick(80);}
static std::vector<uint8_t> font(unsigned salt){std::vector<uint8_t> v(8192);for(unsigned i=0;i<v.size();i++)v[i]=uint8_t((i*73)^(i>>3)^(i>>9)^salt);return v;}
static void font_upload(Lab&l,MistHost<Lab>&h,const std::vector<uint8_t>&v,unsigned slot){
 h.index(slot);h.start();h.transaction(0,0x54,v);h.finish();for(unsigned i=0;i<18000&&l.d.font_busy;i++)l.tick();l.tick(3);
}
static void glyphs(Lab&l,const std::vector<uint8_t>&v){
 for(unsigned i=0;i<v.size();i++){l.d.font_probe_address=i;l.tick();require(l.d.font_probe_bits==v[i],"SPI glyph data or edge differs");}
}
int main(int argc,char**argv){try{
 Verilated::commandArgs(argc,argv);Lab l;raw_reset(l);MistHost<Lab>h{l};
 require(!l.d.font_ready&&!l.d.run_enable&&!l.d.font_probe_bits,"cold boot did not mask font");
 upload(l,h,bios());require(l.d.bios_ready&&!l.d.run_enable,"BIOS alone released CPU");
 auto a=font(0x29),b=font(0xd3);font_upload(l,h,a,4);
 require(l.d.font_ready&&!l.d.font_error&&l.d.bios_ready&&l.d.run_enable,"SPI font verification or target isolation");glyphs(l,a);
 h.transaction(2,0x15,{1,0,0,0});l.tick(3); // Ordinary menu warm reset preserves loaded font.
 require(l.d.font_ready,"warm reset discarded font");h.transaction(2,0x15,{0,0,0,0});
 font_upload(l,h,b,6);require(l.d.font_ready&&l.d.bios_ready,"ordinal font slot damaged BIOS");glyphs(l,b);
 auto short_font=a;short_font.pop_back();font_upload(l,h,short_font,4);
 require(!l.d.font_ready&&l.d.font_error&&!l.d.run_enable&&l.d.bios_ready,"short font accepted or BIOS corrupted");
 font_upload(l,h,a,4);require(l.d.font_ready&&l.d.run_enable,"font recovery failed");
 auto long_font=a;long_font.push_back(0x79);font_upload(l,h,long_font,6);
 require(!l.d.font_ready&&l.d.font_error&&!l.d.run_enable&&l.d.bios_ready,"oversize font accepted");
 font_upload(l,h,b,4);require(l.d.font_ready&&l.d.run_enable,"font reload failed");
 raw_reset(l);require(!l.d.font_ready&&!l.d.run_enable&&!l.d.font_probe_bits,"cold reset retained readiness");
 {Lab p;raw_reset(p);MistHost<Lab> host{p};
  host.index(0);host.start();host.transaction(0,0x54,bios());host.finish();
  // No artificial wait between the BIOS transfer and the font transfer.
  font_upload(p,host,a,4);
  for(unsigned t=0;t<200000&&!p.d.run_enable&&!p.d.management_error;t++)p.tick();
  require(p.d.bios_ready&&p.d.font_ready&&p.d.run_enable&&!p.d.management_error,
          "back-to-back BIOS/font transfers overflowed or clobbered ROM verification");
 }
 std::cout<<"PASS SiDi runtime font: physical SPI, 16384 glyph checks, slots 4/6, BIOS isolation, missing/short/long/reload/reset\n";return 0;
 }catch(const std::exception&e){std::cerr<<"FAIL SiDi runtime font: "<<e.what()<<"\n";return 1;}}
