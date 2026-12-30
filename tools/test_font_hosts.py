# SPDX-License-Identifier: GPL-3.0-or-later
"""Run actual SiDi SPI and decoded MiSTer host regressions with runtime font RAM."""
import argparse,json,os,subprocess,sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]

def main():
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument('--output',required=True,type=Path)
    ap.add_argument('--verilator',required=True,type=Path)
    ap.add_argument('--load-verify',action='store_true',help='build the SiDi loaders with readback verification')
    ap.add_argument('--suite',choices=['sidi-font','sidi-common','mister-common'],required=True)
    a=ap.parse_args();out=a.output.resolve()
    if out.exists()or not out.is_relative_to((ROOT/'build').resolve()):ap.error('new build/ directory required')
    out.mkdir(parents=True);(out/'build_id.v').write_text('`define BUILD_DATE "000000"\n');env=dict(os.environ);env['PATH']='C:/msys64/ucrt64/bin;C:/msys64/usr/bin;'+env['PATH']
    env['VERILATOR_ROOT']=(a.verilator/'share/verilator').as_posix()
    rtl=[ROOT/'rtl/pc1512_font_rom.sv',ROOT/'rtl/pc1512_runtime_font.sv',ROOT/'rtl/pc1512_mist_inputs.sv']
    common=[a.verilator/'bin/verilator_bin.exe','--assert','-Wno-fatal','--Mdir','obj_dir','+incdir+'+str(out),'+incdir+'+str(ROOT/'rtl'),'-CFLAGS',
            '-std=c++20 -D_GLIBCXX_USE_CXX11_ABI=0 -DVL_TIME_CONTEXT']
    # The SiDi menu length comes from the menu source (tools/menu_rows.py), so the
    # test holds whatever the About page says (the release adds a version line).
    sys.path.insert(0,str(ROOT/'tools'));import menu_rows
    common[-1]+=' -DSIDI_MENU_BYTES=%d'%len(menu_rows.menu('sidi').encode('ascii'))
    # MiSTer always verifies; on SiDi it is a build option, off by default.
    verify=a.load_verify or a.suite=='mister-common'
    if verify:common[-1]+=' -DLOAD_VERIFY=1';common.append('-DPC1512_LOAD_VERIFY=1')
    if a.suite=='mister-common':
        src=ROOT/'boards/mister/source';top='pc1512_mister_host_tb'
        rtl += [src/n for n in ['pc1512_mister_manager.sv','pc1512_mister_loader.sv','pc1512_mister_dsp_loader.sv','pc1512_mister_disk.sv','pc1512_mister_inputs.sv','mister_key_stream.sv']]
        rtl += [ROOT/'sim/pc1512_mister_host_tb.sv']
        commands=[('compile',[*common,'--binary','--timing','-j','4','--top-module',top,'+incdir+'+str(src),*rtl])]
    else:
        top='sidi_manager_lab';rtl += [ROOT/'rtl'/n for n in ['pc1512_spi_rx_clock.sv','pc1512_mist_spi.sv','pc1512_mist_osd.sv','pc1512_sidi_manager.sv']]
        rtl += [ROOT/'sim/sidi_manager_lab.sv']
        cpp=ROOT/'sim'/('sidi_runtime_font_test.cpp'if a.suite=='sidi-font'else'sidi_manager_lab_test.cpp')
        commands=[('verilate',[*common,'--cc','--exe','--top-module',top,*rtl,cpp]),
                  ('compile',['C:/msys64/ucrt64/bin/mingw32-make.exe','-C','obj_dir','-f','V'+top+'.mk','-j4','OPT_FAST=-O3'])]
    commands += [('run',[out/'obj_dir'/('V'+top+'.exe')])];steps=[]
    for name,cmd in commands:
        with(out/(name+'.log')).open('wb')as f:r=subprocess.run(list(map(str,cmd)),cwd=out,env=env,stdout=f,stderr=subprocess.STDOUT,timeout=300)
        steps.append({'name':name,'exit_code':r.returncode});print(a.suite,name,r.returncode,flush=True)
        if r.returncode:raise SystemExit(r.returncode)
    (out/'result.json').write_text(json.dumps({'suite':a.suite,'passed':True,'steps':steps,'load_verify':verify,'ARM_firmware_executed':False,'proprietary_data_bundled':False,'physical_tested':False},indent=2)+'\n')

if __name__=='__main__':main()
