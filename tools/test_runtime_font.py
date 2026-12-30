# SPDX-License-Identifier: GPL-3.0-or-later
"""Compile the runtime character store and exercise actual narrow/wide transfers."""
import argparse, hashlib, json, os, subprocess
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--output',required=True,type=Path)
    ap.add_argument('--verilator',required=True,type=Path)
    ap.add_argument('--external-font',type=Path)
    ap.add_argument('--corrupt-write',action='store_true')
    ap.add_argument('--load-verify',action='store_true',help='build the loader with readback verification')
    a=ap.parse_args();out=a.output.resolve()
    if out.exists() or not out.is_relative_to((ROOT/'build').resolve()):ap.error('Use a new build/ directory')
    out.mkdir(parents=True);source=(ROOT/'rtl/pc1512_runtime_font.sv').read_bytes()
    if a.corrupt_write:
        old=b'cells[address_a]<={write_word[8+g],write_word[g]};'
        assert source.count(old)==1
        source=source.replace(old,b'cells[address_a]<={write_word[8+g],(write_word[g]^(g==0))};')
    rtl=out/'pc1512_runtime_font.sv';rtl.write_bytes(source)
    env=dict(os.environ);env['PATH']='C:/msys64/ucrt64/bin;C:/msys64/usr/bin;'+env['PATH']
    env['VERILATOR_ROOT']=(a.verilator/'share/verilator').as_posix()
    commands=[('verilate',[a.verilator/'bin/verilator_bin.exe','--cc','--exe','--assert','-Wno-fatal',
        *(['-DPC1512_LOAD_VERIFY=1'] if a.load_verify else []),'--top-module','pc1512_runtime_font','--Mdir','obj_dir','-CFLAGS','-std=c++20 -D_GLIBCXX_USE_CXX11_ABI=0 -DVL_TIME_CONTEXT',rtl,ROOT/'sim/runtime_font_test.cpp']),
        ('compile',['C:/msys64/ucrt64/bin/mingw32-make.exe','-C','obj_dir','-f','Vpc1512_runtime_font.mk','-j4','OPT_FAST=-O3']),
        ('run',[out/'obj_dir/Vpc1512_runtime_font.exe',*([a.external_font.resolve()] if a.external_font else [])])]
    steps=[]
    for name,cmd in commands:
        with (out/(name+'.log')).open('wb') as f:r=subprocess.run(list(map(str,cmd)),cwd=out,env=env,stdout=f,stderr=subprocess.STDOUT,timeout=300)
        steps.append({'name':name,'exit_code':r.returncode});print(name,r.returncode,flush=True)
        if r.returncode and not(name=='run' and a.corrupt_write):raise SystemExit(r.returncode)
    run_log=(out/'run.log').read_text(encoding='utf-8')
    passed=(steps[-1]['exit_code']!=0 and ('BRAM CRC mismatch' if a.load_verify else 'glyph quadrant') in run_log) if a.corrupt_write else steps[-1]['exit_code']==0
    record={'passed':passed,'load_verify':a.load_verify,'corrupt_write_detected':a.corrupt_write and passed,'steps':steps,
            'source_sha256':hashlib.sha256(source).hexdigest(),'font_data_in_executable':False,
            'external_input_used':bool(a.external_font),'board_programmed':False}
    (out/'result.json').write_text(json.dumps(record,indent=2)+'\n')
    if not passed:raise SystemExit(1)

if __name__=='__main__':main()
