# SPDX-License-Identifier: GPL-3.0-or-later
"""Compare the raster and runtime font with a reference commit, clock for clock.

The reference modules are taken from git (default b822fe0, the last tree with
the falling-edge glyph read), renamed with a _reference suffix, and simulated
beside the current ones by sim/font_path_equivalence_tb.sv. Functional
simulation only: no timing or hardware claim.
"""
import argparse,json,os,re,subprocess
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
MODULES=['pc1512_raster','pc1512_runtime_font']

def main():
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument('--output',required=True,type=Path)
    ap.add_argument('--verilator',required=True,type=Path,help='Verilator installation (with bin/ and share/verilator)')
    ap.add_argument('--reference',default='b822fe0');a=ap.parse_args();out=a.output.resolve()
    if out.exists()or not out.is_relative_to((ROOT/'build').resolve()):ap.error('new build/ directory required')
    out.mkdir(parents=True);env=dict(os.environ);env['PATH']='C:/msys64/ucrt64/bin;C:/msys64/usr/bin;'+env['PATH']
    env['VERILATOR_ROOT']=(a.verilator/'share/verilator').as_posix()
    reference=subprocess.run(['git','rev-parse',a.reference],cwd=ROOT,capture_output=True,text=True,check=True).stdout.strip()
    refs=[]
    for name in MODULES:
        text=subprocess.run(['git','show',f'{reference}:rtl/{name}.sv'],cwd=ROOT,capture_output=True,check=True).stdout.decode()
        text,count=re.subn(rf'\bmodule {name}\b',f'module {name}_reference',text);assert count==1,name
        path=out/f'{name}_reference.sv';path.write_text(text,newline='\n');refs.append(path)
    top='font_path_equivalence_tb'
    rtl=[*(ROOT/f'rtl/{m}.sv' for m in MODULES),ROOT/'rtl/pc1512_sync.sv',ROOT/'rtl/pc1512_rgb_scart.sv',*refs,ROOT/'sim/font_path_equivalence_tb.sv']
    commands=[('compile',[a.verilator/'bin/verilator_bin.exe','--assert','-Wno-fatal','--Mdir','obj_dir','--binary','--timing','-j','4','-O3',
                         '-CFLAGS','-std=c++20 -D_GLIBCXX_USE_CXX11_ABI=0 -DVL_TIME_CONTEXT','--top-module',top,*rtl]),
              ('run',[out/'obj_dir'/('V'+top+'.exe')])];steps=[]
    for name,cmd in commands:
        with(out/(name+'.log')).open('wb')as f:r=subprocess.run(list(map(str,cmd)),cwd=out,env=env,stdout=f,stderr=subprocess.STDOUT,timeout=3600)
        steps.append({'name':name,'exit_code':r.returncode});print(name,r.returncode,flush=True)
        if r.returncode:raise SystemExit(r.returncode)
    log=(out/'run.log').read_text(encoding='utf-8',errors='replace')
    passed='PASS glyph read path'in log
    (out/'result.json').write_text(json.dumps({'suite':'font-path-equivalence','reference':reference,'passed':passed,
        'summary':[l for l in log.splitlines() if l.startswith(('cycles','active','glyph','PASS'))],
        'steps':steps,'physical_tested':False},indent=2)+'\n',newline='\n')
    if not passed:raise SystemExit(1)

if __name__=='__main__':main()
