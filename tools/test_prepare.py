# SPDX-License-Identifier: GPL-3.0-or-later
"""Ensure an ordinary build cannot silently embed a user's character ROM."""
import json,subprocess,sys,tempfile,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class FontBoundary(unittest.TestCase):
    def test_boards_have_no_font_data_inputs(self):
        config=json.loads((ROOT/'config/build-inputs.json').read_text())
        for board in config['boards'].values():
            self.assertTrue(all(x['kind']!='font'for x in board['inputs']))
            self.assertTrue(all(Path(x['destination']).name not in ['pc1512_font.hex','font-map.hex','glyph-data.hex','glyph-rows.hex']for x in board['inputs']))
    def test_build_rejects_original_font_argument(self):
        r=subprocess.run([sys.executable,'-B',str(ROOT/'tools/prepare.py'),'sidi','--verify-only','--font','must-not-be-read.bin'],capture_output=True,text=True)
        self.assertEqual(r.returncode,2);self.assertIn('unrecognized arguments',r.stderr)
    def test_staging_needs_no_private_font_and_creates_no_font_rom(self):
        with tempfile.TemporaryDirectory(prefix='font-boundary-',dir=ROOT/'build')as directory:
            for board in ['sidi','mister']:
                out=Path(directory)/board
                r=subprocess.run([sys.executable,'-B',str(ROOT/'tools/prepare.py'),board,'--output',str(out)],capture_output=True,text=True)
                self.assertEqual(r.returncode,0,r.stderr)
                prepared=json.loads((out/'prepared.json').read_text())
                self.assertFalse(prepared['font']['data_embedded'])
                self.assertTrue(prepared['font']['runtime_load_required'])
                for name in ['pc1512_font.hex','font-map.hex','glyph-data.hex','glyph-rows.hex']:
                    self.assertFalse(any(out.rglob(name)))
                self.assertNotIn('$readmem',next(out.rglob('pc1512_runtime_font.sv')).read_text())
if __name__=='__main__':unittest.main()
