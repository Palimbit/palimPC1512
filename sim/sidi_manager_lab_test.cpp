// SPDX-License-Identifier: GPL-3.0-or-later
#ifndef SIDI_MENU_BYTES
#error "SIDI_MENU_BYTES: the menu length, set by tools/test_font_hosts.py"
#endif
#include "Vsidi_manager_lab.h"
#include "verilated.h"
#include "mist_host.hpp"
#include <array>
#include <iostream>
#include <memory>
// The loaders are tested in both configurations of LOAD_VERIFY.
#ifdef LOAD_VERIFY
const bool VERIFY=true;
#else
const bool VERIFY=false;
#endif
struct Lab {
 VerilatedContext context;Vsidi_manager_lab d{&context};uint64_t time=0,cycles=0;
 std::array<uint32_t,4096> memory{};std::array<uint32_t,1024> option_memory{};bool option_corrupt=false;std::array<uint8_t,64> nv{};
 bool pending=false,corrupt=false,stall=false;unsigned delay=0,writes=0,reads=0;uint32_t reply=0;
 std::vector<uint8_t> keys;int mx=0,my=0;
 bool request_on_mount=false,consume_on_mount=false;unsigned media_accepts=0,warm_pulses=0;
 Lab(){d.spi_ss2_n=d.spi_ss3_n=d.spi_ss4_n=1;d.rtc_seed_ready=1;d.configuration_safe=0;d.media_rsp_ready=0;d.hs_in=d.vs_in=d.cs_in=1;d.keyboard_event_ready=1;}
 void ns(unsigned n){uint64_t end=time+n;while(time<end){unsigned step=unsigned(std::min(end-time,3-time%3));time+=step;context.timeInc(step*3472);if(time%3)continue;
  if(time%6==3){
   if(d.mount_event&&request_on_mount){d.media_valid=1;d.media_lba=9;d.media_offset=5;d.media_write=0;d.eval();request_on_mount=false;}
   if(d.mount_event&&consume_on_mount){d.media_rsp_ready=1;d.eval();consume_on_mount=false;}
   if(d.media_valid&&d.media_ready)media_accepts++;
   if(d.warm_reset)warm_pulses++;
   bool a=d.load_valid&&d.load_ready,r=d.load_rsp_valid&&d.load_rsp_ready;
   uint32_t address=d.load_address,value=d.load_wdata;bool write=d.load_write;
   if(d.rtc_seed_valid&&d.rtc_seed_ready)nv[d.rtc_seed_address]=d.rtc_seed_data;
   if(d.keyboard_event_valid&&d.keyboard_event_ready)keys.push_back(d.keyboard_event_code|(d.keyboard_event_pressed?0:128));
   if(d.mouse_x_step)mx+=d.mouse_x_positive?1:-1;if(d.mouse_y_step)my+=d.mouse_y_positive?1:-1;
   d.rtc_drive_config=nv[35];d.rtc_config_checksum=nv[63];
   d.clk=1;d.eval();cycles++;
   if(r)d.load_rsp_valid=0;
   if(a){bool option_address=address>=0x32000&&address<0x32400;require((option_address||(address>=0x3f000&&address<0x40000))&&d.load_be==15,"loader escaped BIOS and option ROM");require(!pending,"two loader requests");pending=true;delay=2+cycles%11;
    auto &cell=option_address?option_memory[address-0x32000]:memory[address-0x3f000];
    if(write){cell=value;writes++;}else reads++;
    reply=cell^(option_corrupt&&option_address&&address==0x32007?0x100:0)^(corrupt&&!write&&address==0x3f007 ? 0x10000:0);
   }
   if(pending&&delay&&!--delay){d.load_rsp_valid=1;d.load_rdata=reply;pending=false;}
   d.load_ready=!pending&&!d.load_rsp_valid&&!stall&&!d.reset;d.eval();
  }else{d.clk=0;d.eval();}
 }}
 void tick(unsigned n=1){ns(n*6);}
 void reset(){d.reset=0;d.eval();d.reset=1;tick(12);d.reset=0;tick(80);
  // Existing common-bank cases start with an actual user-font transfer.
  MistHost<Lab> h{*this};std::vector<uint8_t>font(8192);for(unsigned i=0;i<font.size();i++)font[i]=uint8_t((i*73)^(i>>3)^(i>>9));
  h.index(4);h.start();h.transaction(0,0x54,font);h.finish();
  for(unsigned i=0;i<18000&&d.font_busy;i++)tick();require(d.font_ready&&!d.font_error,"fixture font transfer/readback");warm_pulses=0;
 }
};
uint32_t crc32(const std::vector<uint8_t>&v){uint32_t c=~0u;for(auto x:v){c^=x;for(int i=0;i<8;i++)c=c&1?(c>>1)^0xedb88320:c>>1;}return ~c;}
std::vector<uint8_t> bios(unsigned n=16384){std::vector<uint8_t>v(n);for(unsigned i=0;i<n;i++)v[i]=(i*73+(i>>5)+0x19)&255;return v;}
void upload(Lab &l,MistHost<Lab>&h,const std::vector<uint8_t>&v,uint8_t index=0){h.index(index);h.start();h.transaction(0,0x54,v);h.finish();for(unsigned i=0;i<200000&&!l.d.bios_ready&&!l.d.management_error;i++)l.tick();l.tick(2);}
uint8_t diskbyte(unsigned lba,unsigned offset){return uint8_t(lba*19+offset*37+(offset>>3));}
void service(Lab&l,MistHost<Lab>&h,std::vector<uint8_t>*written=nullptr){l.tick(12);auto p=h.poll();unsigned flag=p[0]&3;require(p[0]>=0x64&&p[1]==0,"SD status format");unsigned lba=MistHost<Lab>::lba(p);require(lba<720,"ARM requested out-of-range LBA");
 h.transaction(2,0x23,{0});
 if(flag==1){std::vector<uint8_t>v(512);for(int i=0;i<512;i++)v[i]=diskbyte(lba,i);h.transaction(2,0x17,v);}
 else if(flag==2){auto v=h.transaction(2,0x18,std::vector<uint8_t>(512));if(written)*written=v;}
 else throw std::runtime_error("host request lost");l.tick(20);
}
uint8_t media(Lab&l,MistHost<Lab>&h,unsigned lba,unsigned offset,bool write=false,uint8_t data=0,bool error=false,std::vector<uint8_t>*written=nullptr){
 for(unsigned i=0;!l.d.media_ready&&i<100;i++)l.tick();require(l.d.media_ready,"media not ready");
 l.d.media_valid=1;l.d.media_write=write;l.d.media_lba=lba;l.d.media_offset=offset;l.d.media_wdata=data;l.d.eval();l.tick();l.d.media_valid=0;l.d.eval();
 for(unsigned i=0;!l.d.media_rsp_valid&&i<100;i++){if(l.d.arm_read||l.d.arm_write)service(l,h,written);else l.tick();}
 require(l.d.media_rsp_valid,"missing media response");require(bool(l.d.media_error)==error,"media error mismatch");auto v=l.d.media_rdata;auto e=l.d.media_error;l.tick(7);require(l.d.media_rsp_valid&&v==l.d.media_rdata&&e==l.d.media_error,"unstable held media response");l.d.media_rsp_ready=1;l.tick();l.d.media_rsp_ready=0;l.d.eval();return v;
}
int main(int argc,char**argv){try{Verilated::commandArgs(argc,argv);unsigned checks=0;
 {Lab l;l.reset();MistHost<Lab>h{l};h.mode3=true;
  require(l.d.scandoubler_disable&&!l.d.csync_disable,"default TV transport");checks++;
  for(bool mode3:{false,true}){h.mode3=mode3;for(unsigned flags:{0U,0x10U,0x40U,0x50U,0xffU}){
   unsigned warm=l.warm_pulses;h.transaction(2,0x01,{uint8_t(flags),uint8_t(~flags)});
   require(l.d.scandoubler_disable==bool(flags&16)&&l.d.csync_disable==bool(flags&64),"native TV/VGA flags and extra payload ignored");
   require(l.warm_pulses==warm,"video flag reset the guest");checks+=2;
  }}h.mode3=true;h.transaction(2,0x01,{0x10});
  auto conf=h.transaction(2,0x14,std::vector<uint8_t>(1024));std::string text(conf.begin(),conf.end());require(text.find('\0')!=std::string::npos,"menu must terminate within 1024 bytes");text.resize(text.find('\0'));
  require(text.starts_with("PC1512;;S0U,IMG,Floppy A 360K;S1U,IMG,Floppy B;S2U,HDFHD2IMG,Hard disk C:;-;P1,Machine;")&&text.find(";ROM;")==std::string::npos&&text.find("P1O46,Language,English,German,French,Spanish,Danish,Swedish,Italian,Diagnostic;")!=std::string::npos&&text.find("P1OE,EMS 2 MB,Off,On;P1ON,Video memory speed,Original,Fast;P2,Drives;")!=std::string::npos&&text.find("P2OM,Protect C,On,Off;P2OD,Disk timing,Original,Fast;P2F3,ROM,HD controller ROM;")!=std::string::npos&&text.find("FDD ready")==std::string::npos&&text.find("P2,Drives;P2OQR,Drive B,720K,360K,Off;P2O7,")!=std::string::npos&&text.find("P1F4,ROM,Load font;")!=std::string::npos&&text.size()==SIDI_MENU_BYTES&&text.ends_with(";T0,Reset;V,v000000;"),"native mode3 full menu, length as tools/menu_rows.py counts it, past byte 511");checks++;
  require(text.find("P2F3,ROM,HD controller ROM;P1S3U,HD3NVR,Settings file;P3,Audio;")!=std::string::npos&&text.find("Analog output")==std::string::npos&&text.find("P3,Video;")==std::string::npos,"no Video page, Audio follows Drives");checks++;
  // Status bits 25:24 (byte 3 of the status) are reserved: the line rate is
  // always the firmware's scandoubler_disable (mist.ini). Bits 31:28 are set
  // and do nothing; 27:26 (Drive B) stay at 720K.
  for(unsigned select=0;select<4;select++)for(unsigned flags:{0U,0x10U}){
   unsigned warm=l.warm_pulses;h.transaction(2,0x01,{uint8_t(flags)});h.transaction(2,0x1e,{0,0,0,uint8_t(select|0xf0)});
   bool tv=flags&16;
   require(l.d.scandoubler_disable==tv,"reserved bits 25:24 changed the firmware line rate");
   h.transaction(2,0x1e,{0,0,0});require(l.d.scandoubler_disable==tv,"three status bytes changed the line rate");
   h.transaction(2,0x15,{0});require(l.d.scandoubler_disable==tv,"legacy status byte changed the line rate");
   require(l.warm_pulses==warm,"reserved bits 25:24 reset the guest");checks+=4;
  }
  h.transaction(2,0x1e,{0,0,0,0});h.transaction(2,0x01,{0x10});require(l.d.scandoubler_disable,"Auto restored");checks++;
 }
 {
  Lab l;l.reset();MistHost<Lab>h{l};h.select(2);auto first_id=h.byte(0);require(first_id==0xa4,std::string("core ID, got ")+std::to_string(unsigned(first_id)));h.end();
  auto conf=h.transaction(2,0x14,std::vector<uint8_t>(1024));std::string text(conf.begin(),conf.end());require(text.find('\0')!=std::string::npos,"menu must terminate within 1024 bytes");text.resize(text.find('\0'));require(text.find("P1F0,ROM,Load BIOS;")!=std::string::npos && text.find("P2F3,ROM,HD controller ROM;")!=std::string::npos && text.find("P1F4,ROM,Load font;")!=std::string::npos && text.find("English,German,French,Spanish,Danish,Swedish,Italian,Diagnostic;")!=std::string::npos && text.find("P4,About;P4TV,PC1512 for SiDi;P4TV,Core by rtzor;P4TV,palimbit.com;P4TV,GPL-3.0-or-later;P4TV,Version 0.1.0;P4-;P4TV,Third-party components:;P4TV,JTOPL2 by Jotego;P4TV,Sounds: del Campo/Bortolin;P4TV,More in README;P4-;P4TV,Build 000000;T0,Reset;")!=std::string::npos && text.ends_with("V,v000000;"),"separate ROM targets, language choices and complete credits");checks++;
  require(l.d.bios_language_links==7,"default English language links");checks++;
  require(!l.d.drive_sounds_enabled,"drive sounds must default Off");
  for(bool mode3:{false,true}){h.mode3=mode3;for(unsigned op:{0x15U,0x1eU}){
   auto resets=l.warm_pulses;
   for(unsigned mask:{0U,128U,0U,128U,0U}){
    h.transaction(2,op,{0,uint8_t(mask)});require(bool(l.d.drive_sounds_enabled)==bool(mask&128),"drive sounds bit15 lost");
    require(!l.d.ems_selected&&l.d.audio_fm_enable&&l.d.audio_speaker_enable,"drive sounds changes other audio/EMS");
    require(l.warm_pulses==resets,"drive sounds must not reset machine");checks++;
   }
  }}h.mode3=false;
  require(!l.d.ems_selected,"EMS must default Off");for(unsigned op:{0x15U,0x1eU}){h.transaction(2,op,{0,0x40});require(l.d.ems_selected,"EMS status bit14 enable");h.transaction(2,op,{0,0});require(!l.d.ems_selected,"EMS status bit14 disable");checks+=2;}
  for(unsigned lang=0;lang<8;lang++)for(unsigned font=0;font<4;font++)for(unsigned op:{0x15U,0x1eU}){
   h.transaction(2,op,{uint8_t((lang<<4)|(font<<2)|2)});
   require(l.d.bios_language_links==(7-lang)&&l.d.font_configuration==(3-font),"independent language/font fields");checks++;
  }
  h.transaction(2,0x1e,{0});
  auto v=bios();upload(l,h,v);require(l.d.bios_ready&&l.d.run_enable&&!l.d.management_error,"valid BIOS did not release CPU");require(l.writes==4096&&(VERIFY ? l.reads==4096&&l.d.bios_crc==crc32(v):l.reads==0),"BIOS CRC/readback/count");for(unsigned i=0;i<4096;i++)require(l.memory[i]==(uint32_t(v[4*i])|(uint32_t(v[4*i+1])<<8)|(uint32_t(v[4*i+2])<<16)|(uint32_t(v[4*i+3])<<24)),"BIOS lane order");unsigned sum=0;for(int i=20;i<64;i++)sum+=l.nv[i];require((sum&255)==0xaa&&l.nv[35]==0x60,"two-drive NVR seed");checks+=3;
  h.transaction(2,0x1e,{1,0,0,0,0,0,0,0});require(!l.d.run_enable&&l.d.bios_ready,"menu reset hold");h.transaction(2,0x1e,{0,0,0,0,0,0,0,0});require(l.d.run_enable,"menu reset release");checks++;
  for(unsigned bank=0;bank<4;bank++){h.transaction(2,0x1e,{uint8_t(bank<<2)});require(l.d.font_configuration==(3-bank),"font link selection");checks++;}
  h.transaction(2,0x1e,{0});h.mount();require(l.d.media_present&&l.d.write_protected,"A default write protection");
  for(unsigned s=0;s<720;s++){require(media(l,h,s,0)==diskbyte(s,0),"sector miss data");require(media(l,h,s,511)==diskbyte(s,511),"sector boundary data");}checks+=1440;
  for(unsigned i=0;i<512;i++)require(media(l,h,719,i)==diskbyte(719,i),"cached byte");checks+=512;
  media(l,h,720,0,false,0,true);media(l,h,0,0,true,7,true);checks+=2;
  h.transaction(2,0x1e,{2});require(!l.d.write_protected,"write-protect menu");std::vector<uint8_t>written;
  for(unsigned i=0;i<512;i++)media(l,h,17,i,true,uint8_t(i^0xa7),false,&written);
  require(written.size()==512,"ARM did not pull full write");for(unsigned i=0;i<512;i++)require(written[i]==uint8_t(i^0xa7),"write sector TX ordering");checks+=513;
  // Dirty prefix is flushed before changing LBA; no loss through a cache miss.
  media(l,h,18,7,true,0xbc);written.clear();require(media(l,h,19,0,false,0,false,&written)==diskbyte(19,0),"dirty miss read");require(written.size()==512&&written[7]==0xbc,"dirty cache was not flushed");checks++;
  h.mount(737280,1);require(l.d.media_present,"B changed A");h.mount(0);require(!l.d.media_present,"eject failed");media(l,h,0,0,false,0,true);checks+=3;
  h.mount(737280);require(!l.d.media_present&&l.d.management_error,"720KiB accepted as A");checks++;
  // B takes a 360K (720 sectors) or a 720K (1440 sectors) image, nothing else.
  h.mount(368640,1);require((l.d.mounted_units&2)&&l.d.floppy_b_image_40,"360KiB refused as B");
  h.mount(163840,1);require(!(l.d.mounted_units&2)&&l.d.management_error,"160KiB accepted as B");
  h.mount(737280,1);require((l.d.mounted_units&2)&&!l.d.floppy_b_image_40,"720KiB refused as B");checks+=3;
 }
 // Drive B, status bits 27:26 (byte 3 bits 3:2): 720K, 360K, Off, Off.
 // Bit 12 (byte 1 bit 4), once Drive B On/Off, changes nothing. A change
 // of the drive restarts the PC.
 {Lab l;l.reset();MistHost<Lab>h{l};upload(l,h,bios());
  require(l.d.floppy_b_selected&&!l.d.floppy_b_40_selected,"Drive B default 720K");checks++;
  unsigned previous=0;
  for(unsigned code=0;code<8;code++){
   unsigned drive=(code&3)==3?2:code&3,resets=l.warm_pulses;
   h.transaction(2,0x1e,{0,uint8_t(code&4?16:0),0,uint8_t((code&3)<<2)});l.d.configuration_safe=1;l.tick(40);l.d.configuration_safe=0;l.tick(4);
   require(l.d.floppy_b_selected==(drive!=2)&&l.d.floppy_b_40_selected==(drive==1),"Drive B mapping");
   require((l.warm_pulses!=resets)==(drive!=previous),"Drive B restart");checks+=2;previous=drive;
  }
  auto resets=l.warm_pulses;h.transaction(2,0x1e,{0,0,0,12});l.tick(40);
  require(l.warm_pulses==resets&&!l.d.floppy_b_selected,"bit 12 changed drive B");checks++;
 }
 // Native ARM item semantics: a nonempty second field adds its generic loader.
 // Explicit F0 is motherboard BIOS; F3 is a different expansion ROM target.
 {Lab l;l.reset();MistHost<Lab>h{l};auto raw=h.transaction(2,0x14,std::vector<uint8_t>(1024));
  std::string text(raw.begin(),raw.end());require(text.find('\0')!=std::string::npos,"menu must terminate within 1024 bytes");text.resize(text.find('\0'));size_t start=0;unsigned field=0,loaders=0,biosloaders=0,images=0;
  while(start<text.size()){auto end=text.find(';',start);auto item=text.substr(start,end-start);
   // A page prefix P<n> (not a page title P<n>,) comes before the entry letter.
   if(item.size()>2&&item[0]=='P'&&item[2]!=',')item=item.substr(2);
   if(field==1&&!item.empty())loaders++;if(!item.empty()&&item[0]=='F'){loaders++;if(item.starts_with("F0,ROM,Load BIOS"))biosloaders++;}
   if(item.starts_with("S0U,")||item.starts_with("S1U,")||item.starts_with("S2U,"))images++;
   field++;if(end==std::string::npos)break;start=end+1;}
  require(loaders==3&&biosloaders==1&&images==3,"native menu duplicate BIOS or missing image targets");checks++;
 }
 // B is installed independently of its medium, and its NVR update waits for safe reset.
 {Lab l;l.reset();MistHost<Lab>h{l};upload(l,h,bios());h.mount(737280,1);auto mounts=l.d.mounted_units;
  for(unsigned a=14;a<64;a++)l.nv[a]=uint8_t(a*37+0x19);l.nv[35]=0xbd;l.nv[63]=0x89;
  l.d.rtc_drive_config=l.nv[35];l.d.rtc_config_checksum=l.nv[63];l.d.eval();
  for(bool enable:{false,true,false,true}){
   auto old=l.nv;unsigned oldsum=0;for(unsigned a=20;a<64;a++)oldsum+=old[a];
   unsigned resets=l.warm_pulses;h.transaction(2,0x1e,{0,0,0,uint8_t(enable?0:8)});l.tick(30);
   require(l.d.floppy_b_selected==enable&&!l.d.run_enable&&l.nv==old&&l.warm_pulses==resets+1,"B changed before bus-safe reset");checks++;
   l.d.rtc_seed_ready=0;l.d.configuration_safe=1;l.tick();l.d.configuration_safe=0;l.tick(3);
   auto a=l.d.rtc_seed_address,v=l.d.rtc_seed_data;
   for(unsigned i=0;i<47;i++){l.tick();require(l.d.rtc_seed_valid&&l.d.rtc_seed_preserve_calendar&&!l.d.run_enable&&l.d.rtc_seed_address==a&&l.d.rtc_seed_data==v&&l.nv==old,"configuration seed not held under backpressure");checks++;}
   l.d.rtc_seed_ready=1;l.tick(12);unsigned sum=0;for(unsigned a=20;a<64;a++)sum+=l.nv[a];
   require(l.d.run_enable&&((l.nv[35]>>6)&1)==enable&&((sum-oldsum)&255)==0&&l.d.mounted_units==mounts,"B count/checksum or mounted images changed");checks++;
   for(unsigned a=0;a<64;a++)if(a!=35&&a!=63){require(l.nv[a]==old[a],"B overwrote unrelated NVR/calendar");checks++;}
   require((l.nv[35]&0xbf)==(old[35]&0xbf),"B overwrote other drive configuration bits");checks++;
  }
  // A newer B selection during a stalled update must win before CPU release.
  auto stable=l.nv;l.d.rtc_seed_ready=0;h.transaction(2,0x1e,{0,0,0,8});l.d.configuration_safe=1;l.tick();l.d.configuration_safe=0;l.tick(3);
  require(l.d.rtc_seed_valid&&!l.d.run_enable,"pending B update fixture");checks++;
  h.transaction(2,0x1e,{0,0,0,0});require(!l.d.run_enable,"new selection released CPU before old NVR write");checks++;
  l.d.rtc_seed_ready=1;l.tick(24);require(l.d.run_enable&&l.d.floppy_b_selected&&l.nv==stable,"latest B selection lost or checksum accumulated error");checks++;
  // Every other menu bit is independent; audio controls act without resetting BIOS.
  for(unsigned bits=0;bits<8;bits++){
   auto resets=l.warm_pulses;h.transaction(2,0x1e,{0,uint8_t(bits)});
   require(l.d.audio_fm_enable==!(bits&1)&&l.d.audio_speaker_enable==!(bits&4)&&l.warm_pulses==resets,"audio option mapping or unexpected restart");checks++;
  }
  for(unsigned lang=1;lang<8;lang++){auto resets=l.warm_pulses;h.transaction(2,0x1e,{uint8_t(lang<<4),0});require(l.d.bios_language_links==7-lang&&l.warm_pulses==resets+1,"language switch did not restart BIOS");checks++;}
  auto resets=l.warm_pulses;h.transaction(2,0x1e,{0x70,32});require(l.d.disk_fast&&l.warm_pulses==resets+1,"Disk timing, status bit13, resets");checks++;
  resets=l.warm_pulses;h.transaction(2,0x1e,{0x70,32,0x80});require(l.d.video_fast&&l.d.disk_fast&&l.warm_pulses==resets,"Video memory speed, status bit23, no reset");checks++;
  h.transaction(2,0x1e,{0x70,32,0});require(!l.d.video_fast&&l.warm_pulses==resets,"Video memory speed back to Original");checks++;
 }
 // A separate 4KiB ROM target cannot corrupt or replace the 16KiB motherboard.
 for(unsigned hd_index:{3U,5U})for(unsigned variant=0;variant<5;variant++){
  Lab l;l.reset();MistHost<Lab>h{l};h.mode3=true;upload(l,h,bios());auto original=l.memory;auto crc=l.d.bios_crc;
  std::vector<uint8_t>rom(4096);for(unsigned i=3;i<4095;i++)rom[i]=uint8_t(i*31);rom[0]=0x55;rom[1]=0xaa;rom[2]=8;unsigned sum=0;for(auto v:rom)sum+=v;rom.back()=uint8_t(0-sum);
  if(variant==1)rom[0]=0x54;if(variant==2)rom.back()^=1;if(variant==3)rom.pop_back();if(variant==4)l.option_corrupt=true;
  h.index(hd_index);h.start();for(unsigned i=0;i<rom.size();i+=512){auto stop=std::min(size_t(i+512),rom.size());h.transaction(0,0x54,std::vector<uint8_t>(rom.begin()+i,rom.begin()+stop));if(i==0)h.index(0);}
  h.finish();for(unsigned i=0;i<30000&&!l.d.hd_rom_ready&&!l.d.management_error;i++)l.tick();l.tick(2);
  require(l.memory==original&&l.d.bios_ready&&l.d.bios_crc==crc&&l.d.bios_bytes==16384,"option ROM overwrote or invalidated motherboard BIOS");
  require(bool(l.d.hd_rom_ready)==(variant==0||(!VERIFY&&variant==4)),"option ROM exact size/header/checksum/readback validation");
  if(variant==0||variant==4){for(unsigned i=0;i<1024;i++)require(l.option_memory[i]==(uint32_t(rom[i*4])|(uint32_t(rom[i*4+1])<<8)|(uint32_t(rom[i*4+2])<<16)|(uint32_t(rom[i*4+3])<<24)),"option ROM lane order or destination");
   h.transaction(2,0x1e,{0x80,2});require(l.d.hd_selected&&l.d.audio_fm_enable&&l.d.audio_speaker_enable,"independent HD and audio menu bits");}
  checks+=3;
 }
 // Transport clock rate and phase are independent of the service clock.
 for(unsigned half:{6u,12u,24u})for(unsigned phase=0;phase<6;phase++){Lab l;l.ns(phase);l.reset();MistHost<Lab>h{l};h.half=half;h.gap=1;upload(l,h,bios());require(l.d.bios_ready&&!l.d.management_error,"SPI rate/phase/short CS gap");checks++;}
 {Lab l;l.reset();MistHost<Lab>h{l};h.index(0);h.start();h.transaction(0,0x54,bios());h.finish();unsigned polls=0;for(;!l.d.run_enable&&polls<5000;polls++){auto p=h.poll();require(p[0]==0x64,"idle SD poll during BIOS verification");}require(l.d.run_enable&&l.d.bios_ready&&!l.d.management_error&&(polls>32||!VERIFY),"ARM polls overflowed BIOS readback");checks++;}
 for(unsigned phase=0;phase<6;phase++){Lab l;l.ns(phase);l.reset();MistHost<Lab>h{l};h.mode3=true;upload(l,h,bios());require(l.d.bios_ready&&!l.d.management_error,"native ARM mode3 upload");h.mount();require(media(l,h,5,21)==diskbyte(5,21),"native ARM mode3 sector");checks+=2;}
 for(unsigned size:{0u,1u,16383u,16385u}){Lab l;l.reset();MistHost<Lab>h{l};upload(l,h,bios(size));require(!l.d.bios_ready&&!l.d.run_enable&&l.d.management_error,"invalid BIOS size accepted");checks++;}
 {Lab l;l.reset();l.corrupt=true;MistHost<Lab>h{l};upload(l,h,bios());require(VERIFY ? !l.d.bios_ready&&l.d.management_error:l.d.bios_ready&&!l.d.management_error&&l.reads==0,"readback corruption accepted, or read back without LOAD_VERIFY");checks++;}
 for(unsigned index:{7u,63u,64u,65u,66u,68u,69u,70u,128u,133u,197u,255u}){Lab l;l.reset();MistHost<Lab>h{l};h.index(index);h.start();h.transaction(0,0x54,bios(64));h.finish();require(!l.d.run_enable&&l.d.management_error&&l.writes==0,"unknown file index wrote BIOS");checks++;}
 // Manual selections may use legacy menu slots instead of explicit F0.
 // Exercise native-sized 512-byte packets, metadata, both clock modes,
 // exact stored byte order, CRC readback, CPU release and A service afterward.
 for(bool mode3:{false,true})for(unsigned index:{1u,2u}){
  Lab l;l.reset();MistHost<Lab>h{l};h.mode3=mode3;h.index(index);
  h.transaction(0,0x56,std::vector<uint8_t>(32));h.start();auto v=bios();
  for(unsigned off=0;off<v.size();off+=512)h.transaction(0,0x54,std::vector<uint8_t>(v.begin()+off,v.begin()+off+512));
  h.finish();for(unsigned i=0;i<200000&&!l.d.bios_ready&&!l.d.management_error;i++)l.tick();l.tick(2);
  require(l.d.bios_ready&&l.d.run_enable&&!l.d.management_error,"manual BIOS slot did not release CPU: index="+std::to_string(index));
  require(l.d.bios_bytes==16384&&l.writes==4096&&(VERIFY ? l.reads==4096&&l.d.bios_crc==crc32(v):l.reads==0),"manual BIOS slot CRC/count");
  for(unsigned i=0;i<4096;i++)require(l.memory[i]==(uint32_t(v[4*i])|(uint32_t(v[4*i+1])<<8)|(uint32_t(v[4*i+2])<<16)|(uint32_t(v[4*i+3])<<24)),"manual BIOS slot byte order");
  h.mount();require(l.d.media_present&&media(l,h,5,21)==diskbyte(5,21),"A service after manual BIOS slot");checks+=4099;
 }
 for(unsigned index:{1u,2u}){
  for(unsigned size:{0u,16383u,16385u}){Lab l;l.reset();MistHost<Lab>h{l};h.mode3=true;upload(l,h,bios(size),index);require(!l.d.bios_ready&&!l.d.run_enable&&l.d.management_error,"manual BIOS slot accepted wrong length");checks++;}
  Lab l;l.reset();l.corrupt=true;MistHost<Lab>h{l};h.mode3=true;upload(l,h,bios(),index);require(VERIFY ? !l.d.bios_ready&&!l.d.run_enable&&l.d.management_error:l.d.bios_ready&&l.reads==0,"manual BIOS slot accepted corrupted readback, or read back without LOAD_VERIFY");checks++;
 }
 {Lab l;l.reset();MistHost<Lab>h{l};l.stall=true;h.index(0);h.start();h.transaction(0,0x54,bios(256));l.tick(100);require(l.d.management_error&&!l.d.run_enable,"FIFO overflow not fail-closed");checks++;}
 {Lab l;l.reset();MistHost<Lab>h{l};h.mount();l.d.media_valid=1;l.d.media_lba=4;l.tick();l.d.media_valid=0;l.tick(12);h.poll();h.transaction(2,0x17,std::vector<uint8_t>(511));require(l.d.management_error&&l.d.media_rsp_valid&&l.d.media_error,"truncated sector accepted");checks++;}
 {Lab l;l.reset();MistHost<Lab>h{l};h.mount();l.d.media_valid=1;l.d.media_lba=4;l.tick();l.d.media_valid=0;l.tick(12);h.poll();h.mount(0);h.transaction(2,0x17,std::vector<uint8_t>(512,0xee));require(!l.d.media_present&&l.d.media_rsp_valid&&l.d.media_error&&!l.d.arm_read,"late data revived ejected media");checks++;}
 for(bool consume:{false,true}){Lab l;l.reset();MistHost<Lab>h{l};h.mount();l.d.media_valid=1;l.d.media_lba=4;l.d.media_offset=17;l.tick();l.d.media_valid=0;l.tick(12);service(l,h);require(l.d.media_rsp_valid&&!l.d.media_error,"fixture needs held response");auto held=l.d.media_rdata;l.consume_on_mount=consume;h.mount(0);require(!l.d.media_present&&!l.d.arm_read,"eject started stale ARM request");if(consume){require(!l.d.media_rsp_valid&&l.d.media_ready,"mount duplicated consumed response");}else{require(l.d.media_rsp_valid&&!l.d.media_error&&l.d.media_rdata==held,"mount changed held response");l.d.media_rsp_ready=1;l.tick();l.d.media_rsp_ready=0;require(!l.d.media_rsp_valid&&l.d.media_ready,"held response did not drain after mount");}checks++;}
 {Lab l;l.reset();MistHost<Lab>h{l};h.mount();l.request_on_mount=true;h.mount(0);l.d.media_valid=0;l.tick(12);require(l.media_accepts==1&&l.d.media_rsp_valid&&l.d.media_error&&!l.d.arm_read,"mount/request priority accepted stale media");checks++;}
 {Lab l;l.reset();MistHost<Lab>h{l};h.mount();l.d.media_valid=1;l.d.media_lba=4;l.tick();l.d.media_valid=0;l.tick(12);h.poll();h.transaction(2,0x17,std::vector<uint8_t>(513,0xee));require(l.d.management_error&&l.d.media_rsp_valid&&l.d.media_error,"oversize sector accepted");checks++;}
 {Lab l;l.reset();MistHost<Lab>h{l};h.transaction(2,0x1d,std::vector<uint8_t>(15));h.transaction(2,0x1c,{0});require(!l.d.media_present&&l.d.management_error,"truncated mount info accepted");checks++;}
 // The card takes more than a second: the request stays up, and its late sector answers it.
 {Lab l;l.reset();MistHost<Lab>h{l};h.mount();l.d.media_valid=1;l.d.media_lba=4;l.d.media_offset=17;l.tick();l.d.media_valid=0;l.tick(48000010);require(!l.d.management_error&&!l.d.media_rsp_valid&&l.d.arm_read&&l.d.media_present,"slow card: request given up");
  service(l,h);require(l.d.media_rsp_valid&&!l.d.media_error&&l.d.media_rdata==diskbyte(4,17),"slow card: late sector not taken");l.d.media_rsp_ready=1;l.tick();l.d.media_rsp_ready=0;
  // A sector that comes before the firmware has asked is ignored; the request is served afterwards.
  l.d.media_valid=1;l.d.media_lba=5;l.tick();l.d.media_valid=0;l.tick(12);h.transaction(2,0x17,std::vector<uint8_t>(512,0xee));require(!l.d.media_rsp_valid&&l.d.arm_read&&!l.d.management_error,"unpolled stale sector taken for new request");
  service(l,h);require(l.d.media_rsp_valid&&!l.d.media_error&&l.d.media_rdata==diskbyte(5,17),"request after a stale sector");l.d.media_rsp_ready=1;l.tick();l.d.media_rsp_ready=0;
  require(media(l,h,6,12)==diskbyte(6,12)&&l.d.media_present,"drive works after a slow card");checks+=5;
 }
 {Lab l;l.reset();MistHost<Lab>h{l};
  for(bool right:{false,true}){
   auto begin=l.keys.size();if(right)h.transaction(2,0x05,{0xe0,0x14});else h.transaction(2,0x05,{0x14});
   h.transaction(2,0x05,{0x21,0xf0,0x21});
   if(right)h.transaction(2,0x05,{0xe0,0xf0,0x14});else h.transaction(2,0x05,{0xf0,0x14});
   require(std::vector<uint8_t>(l.keys.begin()+begin,l.keys.end())==std::vector<uint8_t>({0x1d,0x2e,0xae,0x9d}),"Ctrl+C make/break translation left/right");checks++;
  }
  for(unsigned modifier:{0x14U,0x11U}){
   auto begin=l.keys.size();h.transaction(2,0x05,{uint8_t(modifier),0xe0,uint8_t(modifier),0xf0,uint8_t(modifier),0x21,0xf0,0x21,0xe0,0xf0,uint8_t(modifier)});
   auto native=modifier==0x14 ? 0x1d:0x38;
   require(std::vector<uint8_t>(l.keys.begin()+begin,l.keys.end())==std::vector<uint8_t>({uint8_t(native),0x2e,0xae,uint8_t(native|128)}),"shared modifier released while other physical key held");checks++;
  }
  l.keys.clear();
  h.transaction(2,0x05,{0x1c,0xf0,0x1c,0xe0,0x71,0xe0,0xf0,0x71,0xe0,0x5a,0xe0,0xf0,0x5a});
  require(l.keys==std::vector<uint8_t>({0x1e,0x9e,0x70,0xf0,0x74,0xf4}),"Amstrad A/DEL/ENTER translation");checks++;
  auto size=l.keys.size();h.transaction(2,0x05,{0xe1,0x14,0x77,0xe1,0xf0,0x14,0xf0,0x77,0xe0,0x12,0xe0,0x7c,0xe0,0xf0,0x7c,0xe0,0xf0,0x12,0x07,0x78});require(l.keys.size()==size,"unsupported Pause/Print/F11/F12 generated fake keys");checks++;
  h.transaction(2,0x02,{9});h.transaction(2,0x03,{0x12});require(l.d.keyboard_joystick==0x1d,"joystick port mapping");h.transaction(2,0x02,{0});require(l.d.keyboard_joystick==0x14,"joystick slots interfere");checks+=2;
  h.transaction(2,0x04,{0x29,3,0xfd});l.tick(300);require(l.mx==3&&l.my==-3&&l.d.keyboard_mouse_buttons==1,"mouse signs/buttons");h.transaction(2,0x04,{0x38,0xff,0xfe});l.tick(300);require(l.mx==2&&l.my==-5,"negative mouse deltas");checks+=2;
  h.transaction(2,0x05,{0x1c,0x1c});require(l.keys.back()==0x1e&&l.keys.size()==size+1,"duplicate host typematic");
  h.transaction(1,0x43,{});l.tick(200);require(l.keys.back()==0x9e&&!l.d.keyboard_joystick&&!l.d.keyboard_mouse_buttons,"OSD focus did not release held inputs");h.transaction(2,0x05,{0x32});require(l.keys.back()==0x9e,"OSD key leaked into guest");h.transaction(1,0x40,{});checks+=3;
  l.d.keyboard_event_ready=0;h.transaction(2,0x05,{0x1c});require(l.d.keyboard_event_valid&&l.d.keyboard_event_code==0x1e,"key not held");h.transaction(2,0x05,{0x32});l.tick(20);require(l.d.keyboard_event_valid&&l.d.keyboard_event_code==0x1e,"key overwritten under backpressure");l.d.keyboard_event_ready=1;l.tick(50);require(l.keys[l.keys.size()-2]==0x1e&&l.keys.back()==0x30,"queued keyboard event lost");checks+=3;
 }
 {Lab l;l.reset();MistHost<Lab>h{l};h.mount();h.transaction(2,0x1e,{2});media(l,h,3,9,true,0xab);h.transaction(2,0x1e,{3});std::vector<uint8_t>w;require(l.d.arm_write,"reset did not request dirty-sector flush");service(l,h,&w);require(w.size()==512&&w[9]==0xab&&!l.d.arm_write,"reset lost dirty prefix");checks++;}
 // Write protection per drive: A bit1, B bit21, C bit22 (status byte 2 bits 5 and 6).
 {Lab l;l.reset();MistHost<Lab>h{l};h.mount();h.mount(737280,1);h.mount(10653696,2);require(l.d.mounted_units==7&&(l.d.unit_write_protected&7)==7,"drives default protected");
  for(unsigned m=0;m<8;m++){h.transaction(2,0x1e,{uint8_t((m&1)<<1),0,uint8_t(((m>>1)&3)<<5)});require((l.d.unit_write_protected&7)==(7&~m),"per-drive write protection");checks++;}
  h.transaction(2,0x15,{0});require((l.d.unit_write_protected&7)==1,"legacy status byte changes only A");checks++;}
 {Lab l;l.reset();MistHost<Lab>h{l};require(!l.d.memory_640_selected,"default must remain512KiB");h.transaction(2,0x1e,{0,8});require(l.d.memory_640_selected,"640KiB menu selection");h.transaction(2,0x1e,{0,0});require(!l.d.memory_640_selected,"512KiB menu restoration");checks+=3;}
 // The native ARM uses43h to enable OSD while capturing the keyboard.
 for(bool mode3:{false,true}){Lab l;l.reset();MistHost<Lab>h{l};h.mode3=mode3;
  for(uint8_t command:{0x40,0x41,0x42,0x43}){h.transaction(1,command,{});require(l.d.osd_enabled==bool(command&1),"OSD native enable flags");checks++;}
  h.transaction(2,0x40,{});require(l.d.osd_enabled,"user command changed OSD enable");checks++;
  h.transaction(1,0x44,{});require(l.d.osd_enabled,"unrelated OSD command changed enable");checks++;
 }
 // Full OSD bitmap and all 640x200 visible samples, with retained video timing.
 {Lab l;l.reset();MistHost<Lab>h{l};std::vector<uint8_t>bitmap(2048);for(unsigned i=0;i<2048;i++)bitmap[i]=uint8_t(i*41+(i>>3));for(int y=0;y<8;y++)h.transaction(1,0x20+y,std::vector<uint8_t>(bitmap.begin()+y*256,bitmap.begin()+(y+1)*256));h.transaction(1,0x43,{});require(l.d.osd_enabled,"OSD enable");
  for(unsigned y=0;y<200;y++)for(unsigned x=0;x<640;x++){l.d.ce_in=0;l.d.hpos=x;l.d.vpos=y;l.d.active=x&1;l.d.eval();l.tick();l.d.r_in=5;l.d.g_in=7;l.d.b_in=9;l.d.ce_in=1;l.d.hs_in=(x%7)!=0;l.d.vs_in=(y%11)!=0;l.d.cs_in=(x%13)!=0;l.d.blank_in=y&1;l.d.eval();l.tick();unsigned r=5,g=7,b=9;if(x>=64&&x<576&&y>=36&&y<164){bool bit=(bitmap[((y-36)/16)*256+(x-64)/2]>>(((y-36)/2)&7))&1;r=g=bit?63:0;b=bit?63:24;}require(l.d.red==r&&l.d.green==g&&l.d.blue==b,"OSD bitmap pixel, including guest video disabled");require(l.d.ce&&l.d.hs==l.d.hs_in&&l.d.vs==l.d.vs_in&&l.d.cs==l.d.cs_in&&l.d.blank==l.d.blank_in,"OSD sync delay");l.d.ce_in=0;l.d.hpos=(x+1)%640;l.d.eval();l.tick(3);require(l.d.red==r&&l.d.green==g&&l.d.blue==b&&!l.d.ce,"OSD changed between pixel enables");}
  h.transaction(1,0x40,{});require(!l.d.osd_enabled,"OSD disable");checks+=128002;
 }
 std::cout<<"{\"passed\":true,\"checks\":"<<checks<<",\"sector_lbas\":720,\"osd_pixels\":128000,\"native_SPI_max_MHz\":24,\"physical_ARM_tested\":false}\n";return 0;
 }catch(const std::exception&e){std::cerr<<"FAIL: "<<e.what()<<"\n";return 1;}}
