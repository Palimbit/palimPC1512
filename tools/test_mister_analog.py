# SPDX-License-Identifier: GPL-3.0-or-later
"""Run the MiSTer video output bench: line rate from forced_scandoubler on a synthetic raster."""
import argparse,json,os,subprocess
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]

def main():
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument('--output',required=True,type=Path)
    ap.add_argument('--verilator',required=True,type=Path,help='Verilator installation (with bin/ and share/verilator)')
    a=ap.parse_args();out=a.output.resolve()
    if out.exists()or not out.is_relative_to((ROOT/'build').resolve()):ap.error('new build/ directory required')
    out.mkdir(parents=True);env=dict(os.environ);env['PATH']='C:/msys64/ucrt64/bin;C:/msys64/usr/bin;'+env['PATH']
    env['VERILATOR_ROOT']=(a.verilator/'share/verilator').as_posix()
    top='pc1512_mister_analog_tb'
    rtl=[ROOT/'rtl/pc1512_video_uniform.sv',ROOT/'boards/mister/source/pc1512_mister_analog.sv',ROOT/'sim/pc1512_mister_analog_tb.sv']
    commands=[('compile',[a.verilator/'bin/verilator_bin.exe','--assert','-Wno-fatal','--Mdir','obj_dir','--binary','--timing','-j','4','-O3',
                         '-CFLAGS','-std=c++20 -D_GLIBCXX_USE_CXX11_ABI=0 -DVL_TIME_CONTEXT','--top-module',top,*rtl]),
              ('run',[out/'obj_dir'/('V'+top+'.exe')])];steps=[]
    for name,cmd in commands:
        with(out/(name+'.log')).open('wb')as f:r=subprocess.run(list(map(str,cmd)),cwd=out,env=env,stdout=f,stderr=subprocess.STDOUT,timeout=1800)
        steps.append({'name':name,'exit_code':r.returncode});print(name,r.returncode,flush=True)
        if r.returncode:raise SystemExit(r.returncode)
    (out/'result.json').write_text(json.dumps({'suite':'mister-analog','passed':True,'steps':steps,'physical_tested':False},indent=2)+'\n')

if __name__=='__main__':main()
