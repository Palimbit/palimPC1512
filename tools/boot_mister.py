#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 rtzor (Palimbit). See LICENSE.
"""Boot your BIOS and a DOS disk on the simulated MiSTer machine and run DIR.

The bench is the complete machine of the MiSTer build with the real hps_io of
the framework and a command-level SDRAM model; only the physical top (PLL,
pins, scaler) is left out. The three files are yours and are read at run time:
a 16 KiB system BIOS, the 8 KiB character generator and a 360 KiB bootable
disk image. Nothing of them is copied into the output except the text screen.

A cold run goes through the whole BIOS memory test and takes well over an
hour; --warm skips that test. It is a functional simulation: it says nothing
about timing or about a real board.
"""
import argparse,hashlib,json,os,re,subprocess
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
SKIP={'pc1512_mister.sv','pc1512_mister_pll.sv','pc1512_mister_sdram_phy.sv','mister_sdram_pins.sv'}
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()

def root_names(disk):
    """Names of the visible files in the root directory of a FAT12 image."""
    bps=int.from_bytes(disk[11:13],'little');reserved=int.from_bytes(disk[14:16],'little');fats=disk[16]
    spf=int.from_bytes(disk[22:24],'little');count=int.from_bytes(disk[17:19],'little');start=(reserved+fats*spf)*bps;names=[]
    for i in range(count):
        e=disk[start+i*32:start+(i+1)*32]
        if not e[0]:break
        if e[0]==0xe5 or e[11]&0x0e:continue
        names.append((e[:8].decode('ascii','replace').rstrip(),e[8:11].decode('ascii','replace').rstrip()))
    return names

def main():
    ap=argparse.ArgumentParser(description=__doc__,formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--bios',required=True,type=Path);ap.add_argument('--font',required=True,type=Path)
    ap.add_argument('--disk',required=True,type=Path);ap.add_argument('--output',required=True,type=Path)
    ap.add_argument('--warm',action='store_true',help='skip the BIOS memory test (much shorter run)')
    ap.add_argument('--verilator',required=True,type=Path);a=ap.parse_args();out=a.output.resolve()
    # build/ may be a link to another disk
    if (ROOT/'build').resolve() not in out.parents or out.exists():ap.error('Use a new directory under build/')
    out.mkdir(parents=True);env=dict(os.environ);env['PATH']='C:/msys64/ucrt64/bin;C:/msys64/usr/bin;'+env['PATH']
    env['VERILATOR_ROOT']=(a.verilator/'share/verilator').as_posix()
    inputs=json.loads((ROOT/'config/build-inputs.json').read_text())['boards']['mister']['inputs'];rtl=[]
    for i in inputs:
        source=ROOT/i['source']
        if i['source'].endswith('.hex'):(out/Path(i['destination']).name).write_bytes(source.read_bytes())
        elif i['source'].endswith(('.sv','.v')) and not i['source'].startswith('boards/mister/sys/') and source.name not in SKIP:rtl.append(source)
    top='pc1512_mister_boot_lab'
    commands=[('verilate',[a.verilator/'bin/verilator_bin.exe','--cc','--exe','--assert','--timescale','1ns/1ps',
        '-Wno-fatal','-Wno-PROCASSWIRE','-DPC1512_LOAD_VERIFY=1','--top-module',top,'--Mdir','obj_dir',
        '-I'+str(ROOT/'boards/mister/source'),'-I'+str(ROOT/'rtl/jt8051'),'-CFLAGS','-std=c++20 -D_GLIBCXX_USE_CXX11_ABI=0 -DVL_TIME_CONTEXT -I'+(ROOT/'sim').as_posix(),
        *rtl,ROOT/'boards/mister/sys/hps_io.sv',ROOT/'sim/sdram_command_model.sv',ROOT/'sim/pc1512_mister_boot_lab.sv',ROOT/'sim/pc1512_mister_boot.cpp']),
        ('compile',['C:/msys64/ucrt64/bin/mingw32-make.exe','-C','obj_dir','-f','V'+top+'.mk','-j4','OPT_FAST=-O3']),
        ('run',[out/'obj_dir'/('V'+top+'.exe'),a.bios.resolve(),a.font.resolve(),a.disk.resolve(),*(['warm'] if a.warm else [])])]
    steps=[]
    for name,cmd in commands:
        with(out/(name+'.log')).open('wb')as f:r=subprocess.run(list(map(str,cmd)),cwd=out,env=env,stdout=f,stderr=subprocess.STDOUT,timeout=7200)
        steps.append({'name':name,'exit_code':r.returncode});print(name,r.returncode,flush=True)
        if r.returncode:raise SystemExit(r.returncode)
    observed=json.loads((out/'run.log').read_text().splitlines()[-1]);screen=(out/'screen.txt').read_text()
    names=root_names(a.disk.read_bytes())
    listed=[n for n in names if re.search(r'^'+re.escape(n[0])+r'\s+'+(re.escape(n[1])+r'\s' if n[1] else ''),screen,re.M)]
    visible=min(len(names),20)  # a long listing scrolls: only the end stays on screen
    passed=bool(observed.get('passed')) and len(listed)>=min(visible,len(names)) and all(n in listed for n in names[-3:])
    record={'passed':passed,'observed':observed,'root_files_on_disk':len(names),'root_files_seen_on_screen':len(listed),
        'bios_sha256':sha(a.bios),'font_sha256':sha(a.font),'disk_sha256':sha(a.disk),'screen_sha256':sha(out/'screen.txt'),'steps':steps,
        'whole_machine':'MiSTer service with the real hps_io and an SDRAM command model','load_verify':True,
        'user_files_copied_to_output':False,'timing_or_board_tested':False}
    (out/'result.json').write_text(json.dumps(record,indent=2)+'\n')
    print(json.dumps({k:record[k] for k in ('passed','observed','root_files_on_disk','root_files_seen_on_screen')}))
    if not passed:raise SystemExit(1)

if __name__=='__main__':main()
