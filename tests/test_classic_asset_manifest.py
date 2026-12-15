"""Source contracts recovered from MainAction, EPA and XFS (not C# names)."""
import importlib.util
import json
from pathlib import Path
import unittest
import hashlib
import struct
import wave
from PIL import Image
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))


ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('classic_import', ROOT / 'scripts/import_classic_mobiles.py')
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)

class ClassicManifest(unittest.TestCase):
    def test_glow_uses_base_epa_and_one_layer(self):
        self.assertEqual(module.table_name('bullet9nl.img'), 'bullet9n.epa')
        self.assertNotIn('bullet14c.img', module.sheet_names(14, 1))
        self.assertNotIn('bullet14c.img', module.sheet_names(14, 2))

    def test_native_data_sources_and_export_presets(self):
        pins = json.loads((ROOT / '.github/ci-tools.json').read_text())['client_sha256']
        classic = ROOT / 'assets/classic'
        combat = classic / 'combat'
        for mobile in ('aduka', 'grub', 'lightning', 'mage'):
            record = json.loads((combat / f'{mobile}.json').read_text())
            self.assertEqual(record['binary_sha256'], pins['GunBound.gme'])
        timing = json.loads((combat / 'shot_timing.json').read_text())
        for name in ('GunBound.gme', 'graphics.xfs', 'sound.xfs'):
            self.assertEqual(timing['source_archives'][name], pins[name])
        physics = classic / 'physics'
        source = json.loads((physics / 'source.json').read_text())
        self.assertEqual(source['source_sha256'], pins['GunBound.gme'])
        for key, filename in [('sine', 'native-sine-f32.bin'), ('angle', 'native-angle-i16.bin')]:
            data = (physics / filename).read_bytes()
            self.assertEqual(len(data), source[key]['size'])
            self.assertEqual(hashlib.sha256(data).hexdigest(), source[key]['sha256'])
        presets = (ROOT / 'export_presets.cfg').read_text().splitlines()
        filters = [line.split('"')[1].split(',') for line in presets if line.startswith('include_filter=')]
        self.assertEqual(len(filters), 3)
        for patterns in filters:
            for pattern in ('mobiles/*/*.json', 'audio/*.json', 'weather/*.json', 'combat/*.json', 'physics/*.bin', 'physics/*.json'):
                self.assertIn('assets/classic/' + pattern, patterns)

    def test_legacy_media(self):
        base = ROOT / 'assets/openbound'
        hashes = (ROOT / 'tests/fixtures/legacy_media.sha256').read_text().splitlines()
        for line in hashes:
            digest, name = line.split('  ', 1)
            self.assertEqual(hashlib.sha256((base / name).read_bytes()).hexdigest(), digest, name)
        self.assertEqual((base / 'ATTRIBUTION.md').read_bytes(),
                         (ROOT / 'assets/licenses/OPENBOUND_ATTRIBUTION.md').read_bytes())
        for name, metadata in json.loads((ROOT / 'assets/classic/mobiles/nak/source.json').read_text()).items():
            self.assertEqual(hashlib.sha256((ROOT / 'assets/classic/mobiles/nak' / name).read_bytes()).hexdigest(),
                             metadata['sha256'], name)

    def test_classic_media(self):
        inventory = json.loads((ROOT / 'tests/fixtures/classic_media.json').read_text())
        self.assertEqual(len(inventory), 245)
        for path, row in inventory.items():
            with self.subTest(path=path):
                asset = ROOT / path
                self.assertFalse((ROOT / row['from']).exists())
                self.assertEqual(hashlib.sha256(asset.read_bytes()).hexdigest(), row['sha256'])
                if asset.suffix == '.json':
                    continue
                meta = (ROOT / (path + '.import')).read_text()
                self.assertIn(f'uid="{row["uid"]}"', meta)
                self.assertEqual(hashlib.sha256(meta.split('[params]')[1].encode()).hexdigest(), row['params'])
                self.assertIn(f'source_file="res://{path}"', meta)
                digest = hashlib.md5(('res://' + path).encode()).hexdigest()
                self.assertEqual(meta.count(f'{asset.name}-{digest}.'), 2)
                if asset.suffix == '.png':
                    with Image.open(asset) as image:
                        pixels = image.convert('RGBA').tobytes()
                    self.assertEqual(hashlib.sha256(pixels).hexdigest(), row['rgba'])
                else:
                    with wave.open(str(asset)) as stream:
                        pcm = stream.readframes(stream.getnframes())
                    self.assertEqual(hashlib.sha256(pcm).hexdigest(), row['pcm'])

    def test_runtime_manifest(self):
        path = ROOT / 'assets/classic/combat/shot_timing.json'
        self.assertTrue(path.exists(), 'Generated source timing manifest must ship in PCK')
        if not path.exists(): return
        meta = json.loads(path.read_text())
        self.assertEqual(len(meta['records']),48)
        rows={(r['game_id'],r['weapon']):r for r in meta['records']}
        self.assertEqual(rows[14,1]['spawn_ticks'],[1,6,11,16])
        self.assertEqual(rows[13,1]['components_per_spawn'],[4])
        for game_id in range(1,17):
            for weapon in range(3):
                row=rows[game_id,weapon]
                for kind in ['fire','blast']:
                    audio=row['sounds'][kind]
                    if not audio['present']:
                        self.assertEqual(audio['resource'], '')
                    if audio['present']:
                        resource = ROOT / audio['resource'].removeprefix('res://')
                        self.assertTrue(resource.exists())
                        with wave.open(str(resource), 'rb') as stream:
                            channels, bits, rate = stream.getnchannels(), stream.getsampwidth()*8, stream.getframerate()
                            align = channels*bits//8
                            header = struct.pack('<HHIIHH',1,channels,rate,rate*align,align,bits)
                            raw = header + stream.readframes(stream.getnframes())
                        self.assertEqual(hashlib.sha256(raw).hexdigest(),audio['sha256'], 'PCM bytes preserve original XES without volume scaling')
                self.assertEqual(sum(row['pose_durations']),row['pose_ticks'])
        missing = {(r['game_id'], r['weapon'], role) for r in meta['records']
                   for role in ('fire', 'blast') if not r['sounds'][role]['present']}
        self.assertEqual(missing, {(15, 0, 'blast'), (15, 1, 'blast'), (15, 2, 'blast'), (16, 2, 'blast')})
        self.assertFalse(rows[15,0]['sounds']['blast']['present'])
        self.assertFalse(rows[16,2]['sounds']['blast']['present'])

    def test_imported_composition(self):
        for kind in ['jd','asate','ice','knight','aduka']:
            meta=json.loads((ROOT / f'assets/classic/mobiles/{kind}/frames.json').read_text())
            self.assertIn('contact_feet',meta)
            self.assertIn('pose_durations',meta)
            for slot in range(1,4):
                sheets=meta['sheets']; body=sheets.get(f'Bullet{slot}.png',{}); light=sheets.get(f'Bullet{slot}Light.png',{})
                self.assertFalse(body and light and body['entry']==light['entry'], 'Glow-only sheets cannot draw twice')
        dragon=json.loads((ROOT / 'assets/classic/mobiles/dragon/frames.json').read_text())
        self.assertNotIn('Bullet1.png',dragon['sheets'])
        self.assertNotIn('Bullet2.png',dragon['sheets'])
        self.assertIn('SSChild.png',dragon['sheets'])
        turtle=json.loads((ROOT / 'assets/classic/mobiles/turtle/frames.json').read_text())
        self.assertEqual(turtle['projectile_composition'][0], 'water_ribbon')
        self.assertTrue((ROOT / 'assets/classic/combat/WaterEffect.png').exists())

if __name__=='__main__': unittest.main()
