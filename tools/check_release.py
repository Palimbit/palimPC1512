# SPDX-License-Identifier: GPL-3.0-or-later
"""Check the source inventory, the absence of ROM or disk payloads (other than the
verified blank hard disk zips) and the documentation links."""
import hashlib,json,re,subprocess,sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def main():
    # PUBLICATION.json exists only in the release repository.
    publication=ROOT/'PUBLICATION.json'
    record=json.loads(publication.read_text()) if publication.is_file() else {}
    for name,digest in record.get('files_sha256',{}).items():
        if hashlib.sha256((ROOT/name).read_bytes()).hexdigest()!=digest:raise ValueError('Curated source changed: '+name)
    for board in ['sidi','mister']:subprocess.run([sys.executable,'-B',str(ROOT/'tools/prepare.py'),board,'--verify-only'],check=True)
    blocked={'.rom','.img','.ima','.bin','.exe','.com','.sys','.rbf','.sof','.pof','.jic','.hdf','.vhdx','.zip','.pdf','.gz','.hex'}
    # The only payloads allowed are the blank hard disk zips, and only when
    # they are exactly what tools/make_blank_disks.py makes.
    import make_blank_disks
    blank=make_blank_disks.check();allowed={r['zip']for r in blank}
    for p in ROOT.rglob('*'):
        relative=p.relative_to(ROOT)
        if relative.parts[0]in['.git','build','private','vendor','__pycache__']:continue
        if p.is_file()and p.suffix.lower()in blocked and relative.as_posix()not in allowed:raise ValueError('Unexpected payload: '+str(relative))
    for p in [ROOT/'README.md',ROOT/'NOTICE.md',*(ROOT/'docs').glob('*.md')]:
        text=p.read_text(encoding='utf-8-sig')
        if '\ufffd'in text:raise ValueError('Invalid UTF-8 documentation')
        for link in re.findall(r'(?<!!)\[[^]]+\]\(([^)]+)\)',text):
            if '://'in link or link.startswith(('#','mailto:')):continue
            if not(p.parent/link.split('#')[0]).exists():raise ValueError('Broken source documentation link: '+link)
    print(json.dumps({'passed':True,'private_payloads_in_source':False,'blank_disks_checked':sorted(allowed),'publication_record_checked':bool(record),
        'publication_authorized':False}))
if __name__=='__main__':main()
