# SPDX-License-Identifier: GPL-3.0-or-later
"""Check the synthesis RAM branch against the externally installed Intel model."""
import argparse,hashlib,json,os,subprocess
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--output',required=True,type=Path);ap.add_argument('--iverilog',required=True,type=Path)
    ap.add_argument('--vendor-model',required=True,type=Path);ap.add_argument('--cyclone-v',action='store_true')
    ap.add_argument('--extra-glyph-cycle',action='store_true');a=ap.parse_args();out=a.output.resolve()
    if out.exists()or not out.is_relative_to((ROOT/'build').resolve()):ap.error('new build/ path required')
    out.mkdir(parents=True);source=(ROOT/'rtl/pc1512_runtime_font.sv').read_bytes()
    if a.extra_glyph_cycle:
        old=b'.outdata_reg_b("UNREGISTERED")';assert source.count(old)==1
        source=source.replace(old,b'.outdata_reg_b("CLOCK1")')
    rtl=out/'pc1512_runtime_font.sv';rtl.write_bytes(source)
    env=dict(os.environ);env['PATH']='C:/msys64/ucrt64/bin;'+env['PATH'];model=a.vendor_model.resolve()
    commands=[('compile',[a.iverilog/'iverilog.exe','-g2012','-DSYNTHESIS',
        *([]if a.cyclone_v else['-DPC1512_FONT_CYCLONE_IV']),'-s','font_primitive_tb','-o',out/'sim.vvp',
        rtl,ROOT/'sim/font_primitive_tb.sv',model]),('run',[a.iverilog/'vvp.exe',out/'sim.vvp'])]
    steps=[]
    for name,cmd in commands:
        with(out/(name+'.log')).open('wb')as f:r=subprocess.run(list(map(str,cmd)),cwd=out,env=env,stdout=f,stderr=subprocess.STDOUT,timeout=120)
        steps.append({'step':name,'exit_code':r.returncode});print(name,r.returncode,flush=True)
        if r.returncode and not(name=='run'and a.extra_glyph_cycle):raise SystemExit(r.returncode)
    log=(out/'run.log').read_text(encoding='utf-8',errors='replace')
    passed=steps[-1]['exit_code']!=0 and 'glyph byte/edge differs'in log if a.extra_glyph_cycle else 'PASS installed RAM model'in log
    record={'passed':passed,'extra_cycle_negative_detected':a.extra_glyph_cycle and passed,
            'target':'Cyclone V'if a.cyclone_v else'Cyclone IV E','model_sha256':hashlib.sha256(model.read_bytes()).hexdigest(),
            'vendor_model_is_external_not_redistributed':True,'physical_tested':False,'steps':steps}
    (out/'result.json').write_text(json.dumps(record,indent=2)+'\n')
    if not passed:raise SystemExit(1)

if __name__=='__main__':main()
