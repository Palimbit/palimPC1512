# SPDX-License-Identifier: GPL-3.0-or-later
"""Build a prepared board and assemble only after its explicit timing gate."""
import argparse,csv,json,os,re,subprocess,shutil
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def write_readme(rbf,board,build_date):
    """Put dist/README.txt next to the bitstream as PC1512_README.txt.

    Lines that start with [SiDi] or [MiSTer] are kept, without the tag, only
    for that board; @BOARD@ and @BUILD_DATE@ are filled in.
    """
    name={'sidi':'SiDi','mister':'MiSTer'}[board];lines=[]
    for line in(ROOT/'dist/README.txt').read_text(encoding='ascii').splitlines():
        tag=line[1:line.find(']')]if line.startswith('[')else None
        if tag in('SiDi','MiSTer'):
            if tag!=name:continue
            line=line[len(tag)+3:]
        line=line.replace('@BOARD@',name).replace('@BUILD_DATE@','20'+build_date[:2]+'-'+build_date[2:4]+'-'+build_date[4:])
        if len(line)>80:raise ValueError('README line over 80 columns: '+line)
        lines.append(line)
    readme=rbf.parent/'PC1512_README.txt';readme.write_text('\n'.join(lines)+'\n',encoding='ascii',newline='\n')
    return readme
def copy_blank_disks(rbf,board):
    """Put the blank hard disk zips of dist/blank-disks next to the bitstream.

    They are checked first against tools/make_blank_disks.py. The menu settings
    of the SiDi firmware go only with the SiDi build.
    """
    import make_blank_disks
    records=[r for r in make_blank_disks.check()if board=='sidi'or Path(r['zip']).name!=make_blank_disks.MENU_ZIP]
    for r in records:shutil.copyfile(ROOT/r['zip'],rbf.parent/Path(r['zip']).name)
    return {Path(r['zip']).name:r['zip_sha256']for r in records}
def hdmi_counter(report):
    """The HDMI clock must come from output counter 5 of its PLL.

    The framework's sys/pll_cfg/pll_cfg_hdmi.v writes the divider of that
    counter only. With the clock on another one the fit is good and the
    timing closes, but the divider keeps its start value on the board.
    """
    text=report.read_text(encoding='utf-8',errors='replace')
    found=re.findall(r'^; +-- pll_hdmi:[^;]*output_counter +;.*?-- Output Clock Location +; *(\S+)',text,re.M|re.S)
    if found!=['PLLOUTPUTCOUNTER_X0_Y5_N1']:raise ValueError(f'HDMI clock on {found}, not on output counter 5 (PLLOUTPUTCOUNTER_X0_Y5_N1)')
    return found[0]
def main():
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument('directory',type=Path)
    ap.add_argument('--quartus-bin',type=Path,default=os.environ.get('PALIM_QUARTUS_BIN'));ap.add_argument('--synthesis-only',action='store_true')
    ap.add_argument('--date',metavar='YYMMDD',help='build date shown in the menu, to repeat an earlier build; today if not given')
    a=ap.parse_args();out=a.directory.resolve()
    if not out.is_relative_to((ROOT/'build').resolve()):ap.error('Prepared directory must be below build/')
    record=json.loads((out/'prepared.json').read_text());board=record['board'];project='pc1512'if board=='sidi'else'PC1512'
    folder=a.quartus_bin
    def tool(name):
        found=folder/(name+('.exe'if os.name=='nt'else''))if folder else shutil.which(name)
        if not found:raise ValueError('Set PALIM_QUARTUS_BIN or --quartus-bin')
        return str(found)
    steps=[('map',[tool('quartus_map'),project])]
    if not a.synthesis_only:steps += [('fit',[tool('quartus_fit'),project]),('sta',[tool('quartus_sta'),'-t','sidi-pc-timing.tcl'if board=='sidi'else'timing.tcl'])]
    # The menus show the build date; the framework's pre-flow script does not
    # run when the tools are called one by one, so the date is written here.
    from datetime import datetime
    if a.date and (len(a.date)!=6 or not (a.date.isascii() and a.date.isdigit())):ap.error('--date takes six digits, YYMMDD')
    build_date=(datetime.strptime(a.date,'%y%m%d') if a.date else datetime.now()).strftime('%y%m%d')
    (out/'build_id.v').write_text(f'`define BUILD_DATE "{build_date}"\n')
    result={'board':board,'build_date':build_date,'steps':[],'RBF_generated':False,'font_data_embedded':False,'build_time_original_font_required':False,'physical_tested':False,'SAM7S_worst_case_closed':False if board=='sidi'else None}
    for name,cmd in steps:
        with(out/(name+'.log')).open('wb')as f:p=subprocess.run(cmd,cwd=out,stdout=f,stderr=subprocess.STDOUT,timeout=3600)
        result['steps'].append({'name':name,'exit_code':p.returncode});print(name,p.returncode,flush=True)
        (out/'build-result.json').write_text(json.dumps(result,indent=2)+'\n')
        if p.returncode:raise SystemExit(p.returncode)
        if name=='fit' and board=='mister':result['hdmi_counter']=hdmi_counter(out/'output_files/PC1512.fit.rpt')
    if a.synthesis_only:return
    gate=dict(line.split()for line in(out/'timing-gate.txt').read_text().splitlines())
    if gate.get('TIMING_PASSED')!='1':raise ValueError('Board timing gate failed')
    if board=='sidi':
        from sidi_spi_exception import validate_gate
        validate_gate(out)
    with(out/'asm.log').open('wb')as f:p=subprocess.run([tool('quartus_asm'),project],cwd=out,stdout=f,stderr=subprocess.STDOUT,timeout=600)
    if p.returncode:raise SystemExit(p.returncode)
    import hashlib
    rbf=out/('reports/pc1512.rbf'if board=='sidi'else'output_files/PC1512.rbf')
    readme=write_readme(rbf,board,build_date)
    result.update(RBF_generated=True,RBF_sha256=hashlib.sha256(rbf.read_bytes()).hexdigest(),RBF_local_only=True,
        README=readme.name,README_sha256=hashlib.sha256(readme.read_bytes()).hexdigest(),blank_disks=copy_blank_disks(rbf,board))
    (out/'build-result.json').write_text(json.dumps(result,indent=2)+'\n')
    print(json.dumps(result))

if __name__=='__main__':main()
