"""Recorta de cada corpo novo só os quadros do idle, que a sala e o loading desenham.

Uso: python3 scripts/build_mobile_idle_hd.py
Rodar de novo sempre que CharacterSpritesheet.png de assets/hd/beta/mobiles mudar.
"""
import hashlib
import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
COLUMNS = 20
# O Nak não tem poses em frames.json: idle e bolha de chiclete (nak_sprite.gd).
NAK = [*range(20), *range(301, 321)]
Image.MAX_IMAGE_PIXELS = None


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def strip(source, target, cell, scale, frames):
    """Mesmos pixels da folha, 20 quadros por linha, na ordem de `frames`."""
    width, height = (round(side * scale) for side in cell)
    sheet = Image.open(source).convert('RGBA')
    result = Image.new('RGBA', (COLUMNS * width, -(-len(frames) // COLUMNS) * height))
    for index, frame in enumerate(frames):
        left, top = frame % COLUMNS * width, frame // COLUMNS * height
        result.paste(sheet.crop((left, top, left + width, top + height)),
                     (index % COLUMNS * width, index // COLUMNS * height))
    result.save(target, optimize=True)
    settings = Path(f'{target}.import')
    if not settings.exists():
        # O Godot completa uid e destino; os parâmetros são os da folha, mas sem perdas (ADR-188).
        params = Path(f'{source}.import').read_text(encoding='utf-8').split('[params]')[1].replace('compress/mode=1', 'compress/mode=0')
        settings.write_text('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]' + params, encoding='utf-8')
    return {'size': list(result.size), 'source_sha256': sha256(source), 'sha256': sha256(target)}


def main():
    for path in sorted((ROOT / 'assets/hd/beta/mobiles').glob('*/catalog.json')):
        folder, catalog = path.parent, json.loads(path.read_text(encoding='utf-8'))
        meta = json.loads((ROOT / catalog['frames_json']['file']).read_text(encoding='utf-8'))
        frames = NAK if catalog['kind'] == 'nak' else sorted(set(meta['poses']['idle']))
        idle = {'frames': frames, **strip(folder / 'CharacterSpritesheet.png', folder / 'Idle.png',
                                          catalog['cell'], catalog['scale'], frames)}
        # A luz do casco do Nak é vazia nesses quadros.
        if catalog['kind'] == 'grub':
            idle['light'] = strip(folder / 'CharacterSpritesheetLight.png', folder / 'IdleLight.png',
                                  catalog['light']['cell'], catalog['light']['scale'], frames)
        catalog['idle'] = idle
        path.write_text(json.dumps(catalog, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
        print(catalog['kind'], idle['size'], len(frames))


if __name__ == '__main__':
    main()
