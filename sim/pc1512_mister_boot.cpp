// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 rtzor (Palimbit). See LICENSE.
// Boots the user's BIOS and DOS disk on the whole MiSTer machine: the files go
// in through hps_io as on the board, the keyboard types DIR, and the text
// screen is read back from the simulated memory.
//   Vpc1512_mister_boot_lab <bios 16 KiB> <font 8 KiB> <disk 360 KiB> [warm]
// "warm" plants the warm-boot mark so the BIOS skips its memory test.
#include "Vpc1512_mister_boot_lab.h"
#include "verilated.h"
#include "hps_host.hpp"
#include <fstream>
#include <iostream>

struct Lab {
    VerilatedContext ctx;
    Vpc1512_mister_boot_lab d{&ctx};
    uint64_t cycles=0;
    unsigned writes=0,reads=0,probes=0;
    void tick(unsigned count=1) {
        while(count--) {
            d.clk=0;d.memory_clk=0;d.eval();
            if(d.load_accept) { if(d.load_write)++writes;else ++reads; }
            d.clk=1;d.memory_clk=1;d.eval();
            ctx.timeInc(1);++cycles;
            if(!d.cold_reset) {
                require(!d.management_error,"host manager fault");
                require(!d.dma_fault && !d.unsupported,"guest DMA or CPU fault");
                if(d.fault) {
                    // DOS probes the unimplemented port 72h and carries on.
                    if(d.fault_address!=0x72) {
                        std::cerr<<"Unexpected guest bus fault at "<<std::hex<<d.fault_address<<std::dec<<'\n';
                        throw std::runtime_error("guest bus fault");
                    }
                    ++probes;
                }
            }
        }
    }
    unsigned peek(unsigned address) { d.peek_address=address>>1;d.eval();return d.peek_data; }
    std::string screen() {
        std::string image;
        for(unsigned row=0;row<25;++row) {
            for(unsigned col=0;col<80;++col) {
                unsigned c=peek(0x200000+(row*80+col)*2)&255;
                image+=c>=32 && c<127 ? char(c) : ' ';
            }
            image+='\n';
        }
        return image;
    }
};

static std::vector<uint8_t> file(const char* name,size_t size,const char* what) {
    std::ifstream input(name,std::ios::binary);
    std::vector<uint8_t> data{std::istreambuf_iterator<char>(input),{}};
    require(data.size()==size,what);
    return data;
}
static unsigned prompts(const std::string& screen) {
    unsigned n=0;
    for(size_t at=0;(at=screen.find("A>",at))!=std::string::npos;++at)++n;
    return n;
}

int main(int argc,char**argv) {
    try {
        require(argc==4 || (argc==5 && std::string(argv[4])=="warm"),"usage: <bios> <font> <disk> [warm]");
        const bool warm=argc==5;
        auto rom=file(argv[1],16384,"BIOS must be 16 KiB");
        auto font=file(argv[2],8192,"character generator must be 8 KiB");
        auto disk=file(argv[3],368640,"disk image must be 360 KiB");
        Lab l;
        l.d.warm_fixture=warm;
        l.d.cold_reset=1;l.tick(24);l.d.cold_reset=0;l.tick(22000);
        require(l.d.initialized && l.d.cpu_reset && !l.d.bios_ready,"memory initialized with the CPU held");
        HpsHost<Lab> h{l};
        require(l.d.host_wide && h.config(64).find("PC1512;;")==0,"hps_io configuration string");
        const uint16_t options=0x4800; // 640 KiB, EMS board on
        h.command(false,0x1e,{uint16_t(options | 1)}); // hold reset while the files load
        h.upload(rom);
        for(unsigned i=0;i<1000000 && !l.d.bios_ready;i++)l.tick();
        require(l.d.bios_ready && l.writes==4096 && l.reads==4096,"BIOS written and read back");
        for(unsigned i=0;i<rom.size();i+=2)
            require(l.peek(0xfc000+i)==unsigned(rom[i]|(unsigned(rom[i+1])<<8)),"BIOS byte order in memory");
        h.upload(font,64);
        for(unsigned i=0;i<1000000 && !l.d.font_ready;i++)l.tick();
        require(l.d.font_ready,"character generator loaded");
        require(l.d.cpu_reset,"CPU held until the files are in");
        h.mount(368640,true,0);
        h.command(false,0x1e,{options});

        unsigned sectors=0;
        bool asked=false;
        uint64_t asked_at=0;
        std::string screen,previous;
        for(uint64_t end=l.cycles+(warm ? 1200000000ull : 2600000000ull);l.cycles<end;l.tick()) {
            if(l.d.sd_rd || l.d.sd_wr) {
                require(l.d.sd_rd==1 && !l.d.sd_wr,"only reads of drive A are expected");
                h.service(disk);++sectors;
            }
            if(l.cycles%262144!=0)continue;
            screen=l.screen();
            if(l.cycles%16777216==0) {
                std::ofstream("screen-live.txt")<<screen;
                std::cerr<<"progress: "<<l.cycles<<" cycles, "<<sectors<<" sector reads\n";
            }
            if(!asked && prompts(screen)>=1) {
                std::ofstream("screen-prompt.txt")<<screen;
                for(auto code:{0x23,0x43,0x2d,0x5a}) { // D I R Enter, scan set 2
                    h.key(code);l.tick(3000);h.key(code,false);l.tick(3000);
                }
                asked=true;asked_at=l.cycles;
            } else if(asked && l.cycles-asked_at>20000000) {
                // The listing is complete when the prompt is back on the last text
                // line and the screen has stopped changing. A long listing scrolls
                // the typed command off the screen, so that is not looked for.
                auto last=screen.find_last_not_of(" \n");
                const bool settled=screen==previous;
                previous=screen;
                if(settled && last!=std::string::npos && last>=1 && screen.compare(last-1,2,"A>")==0) {
                    std::ofstream("screen.txt")<<screen;
                    std::cout<<"{\"passed\":true,\"memory_test_skipped\":"<<(warm?"true":"false")<<",\"cycles\":"<<l.cycles<<",\"prompt_cycle\":"<<asked_at
                             <<",\"sector_reads\":"<<sectors<<",\"port_72h_probes\":"<<l.probes
                             <<",\"conventional_KiB\":"<<((l.peek(0x412)>>8)|((l.peek(0x414)&255)<<8))<<"}\n";
                    return 0;
                }
            }
        }
        std::ofstream("screen.txt")<<screen;
        throw std::runtime_error(asked ? "DIR did not finish; see screen.txt" : "no DOS prompt; see screen.txt");
    } catch(const std::exception& error) { std::cerr<<error.what()<<'\n';return 1; }
}
