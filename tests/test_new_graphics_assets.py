"""Cobertura de "Novos gráficos": toda imagem que o jogo desenha tem versão nova."""
import hashlib
import json
import struct
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ART = json.loads((ROOT / "assets/hd/beta/art.json").read_text())["assets"]

# Prefixo -> por que a original basta (ADR-172).
EXEMPT = {
    "assets/classic/mobiles/": "corpo e tiros em assets/hd/beta/mobiles (test_mobiles_hd_beta)",
    "assets/xfs/avatars/": "peças e retratos em assets/hd/avatars/xfs (abaixo)",
    "assets/openbound/avatars/": "peças antigas em assets/hd/avatars/catalog.json",
    "assets/launcher/": "pôster e ícone já são arte própria em alta definição",
    "assets/art/": "fundo próprio em alta definição; scarab e tortoise não são usados",
    "assets/openbound/bigfoot/": "reserva do mobile, sem uso com a folha do cliente",
    "assets/openbound/mage/": "reserva do mobile, sem uso com a folha do cliente",
    "assets/openbound/maps/": "colisão e reserva; o jogo desenha o mapa do cliente",
    "assets/openbound/shop/": "loja antiga, substituída pela original (ADR-130)",
    "assets/openbound/thor/": "reserva do Thor do cliente",
    "assets/classic/weather/": "reserva de assets/xfs/weather",
    "assets/xfs/hud_options_fallback/": "reserva da janela de opções do cliente",
}
# Reservas que só aparecem se a imagem do cliente falhar, e folhas sem uso.
UNUSED = {
    "assets/openbound/hud/": {"PopupAccept", "OptionsBar", "ActionBar", "OptionsBarIntensityPointer", "OptionsBackground", "SkipTurn", "Options", "ShotSelector", "OptionsRadioButton", "PreviousShootingStrenghtPointer", "ShotStrenghtSelector"},
    "assets/openbound/items/": {"TeleportBullet", "Teleport1", "Teleport2"},
    "assets/openbound/weather/": {"Force", "Tornado", "LightningSE", "ElectricityParticle", "Electricity", "ForceParticle"},
    "assets/xfs/hud/": {"OptionsBarFrame", "OptionsBar", "ActionBar", "OptionsBarIntensityPointer", "OptionsBackground", "OptionsRadioButton", "PreviousShootingStrenghtPointer"},
    "assets/xfs/items/": {"Teleport2"},
    # A palavra do botão virou texto; room_text é a fonte antiga dos nomes.
    "assets/classic/room/settings/": {"room_settings_word", "room_settings_word_original", "room_settings_word_aligned", "room_settings_word_finished", "room_settings_word_isolated", "room_settings_word_complete", "room_settings_word_polished", "room_settings_word_spaced", "room_footer_shell_alpha", "room_text"},
}


def webp_size(path):
    head = path.read_bytes()[:30]
    kind = head[12:16]
    if kind == b"VP8X":
        return 1 + int.from_bytes(head[24:27], "little"), 1 + int.from_bytes(head[27:30], "little")
    if kind == b"VP8L":
        bits = int.from_bytes(head[21:25], "little")
        return (bits & 0x3FFF) + 1, (bits >> 14 & 0x3FFF) + 1
    return struct.unpack("<HH", head[26:30])[0] & 0x3FFF, struct.unpack("<HH", head[26:30])[1] & 0x3FFF


def png_size(path):
    return struct.unpack(">II", path.read_bytes()[16:24])


# Fora dos pacotes: reservas e telas antigas que nenhum código do jogo carrega (ADR-188).
NOT_PACKED = {
    "assets/hd/shop/*", "assets/hd/maps/*", "assets/hd/hud/*", "assets/hd/items/*", "assets/openbound/music/*",
    "assets/hd/bigfoot.png", "assets/hd/mage.png", "assets/hd/rider.png", "assets/hd/heroes.png", "assets/hd/pilot_seated.png",
}


class NewGraphicsAssets(unittest.TestCase):
    def test_every_entry_matches_its_original(self):
        self.assertGreater(len(ART), 600)
        for original, entry in ART.items():
            with self.subTest(original):
                source, file = ROOT / original, ROOT / entry["file"]
                self.assertEqual(hashlib.sha256(source.read_bytes()).hexdigest(), entry["sha256"], "a original mudou: remontar a arte nova")
                if original.endswith("/foreground.png"):
                    # O mapa novo guarda só a faixa com terreno (recorte do catálogo).
                    self.assertTrue(all(a <= b for a, b in zip(entry["size"], png_size(source))))
                else:
                    self.assertEqual(png_size(source), tuple(entry["size"]))
                self.assertEqual(webp_size(file), tuple(round(v * entry["scale"]) for v in entry["size"]))
                self.assertIn('importer="image"', Path(str(file) + ".import").read_text())

    def test_side_scenery_is_complete_and_packed(self):
        folder = ROOT / "assets/hd/beta/art/cenario"
        self.assertEqual({p.name for p in folder.glob("*.webp")}, {"vila_esquerda.webp", "vila_direita.webp"})
        for file in folder.glob("*.webp"):
            self.assertEqual(webp_size(file), (268 * 3, 600 * 3))
            self.assertIn('importer="image"', Path(str(file) + ".import").read_text())
        self.assertNotIn("assets/hd/beta", "".join(line for line in (ROOT / "export_presets.cfg").read_text().splitlines() if line.startswith("exclude_filter=")))

    def test_no_active_image_is_left_behind(self):
        scenery = {
            row["texture"].replace("res://", "")
            for catalog in (ROOT / "assets/xfs/maps").glob("*/catalog.json")
            for row in self.rows(json.loads(catalog.read_text()))
        } | {f"assets/xfs/maps/mos/mos{i}.png" for i in range(1, 6)}  # o Miramo já usa o cenário completo
        missing = []
        for folder in ("classic", "xfs", "openbound", "launcher", "art"):
            for path in sorted((ROOT / "assets" / folder).rglob("*.png")):
                name = path.relative_to(ROOT).as_posix()
                if name in ART or name in scenery or any(name.startswith(p) for p in EXEMPT):
                    continue
                if any(name.startswith(p) and path.stem in names for p, names in UNUSED.items()):
                    continue
                missing.append(name)
        self.assertEqual(missing, [])

    def rows(self, value):
        """Enfeites dos mapas: desligados no jogo (scenery_enabled falso)."""
        if isinstance(value, dict):
            if "scenery" in value:
                self.assertFalse(value.get("scenery_enabled", False), "enfeite ligado precisa de arte nova")
                yield from value["scenery"]
            for item in value.values():
                yield from self.rows(item)
        elif isinstance(value, list):
            for item in value:
                yield from self.rows(item)

    def test_every_avatar_has_pieces_and_a_portrait(self):
        records = json.loads((ROOT / "assets/xfs/avatars/catalog.json").read_text())["records"]
        hd = json.loads((ROOT / "assets/hd/avatars/xfs/catalog.json").read_text())
        for record in records:
            with self.subTest(record["key"]):
                for index in range(len(record.get("layers", []))):
                    self.assertIn(f"{record['key']}|layer:{index}", hd["layers"])
                portrait = str(record.get("portrait", "")).replace("res://", "")
                if portrait and record.get("layers"):
                    self.assertTrue(record["key"] in hd["portraits"] or portrait in ART)

    def test_avatar_motion_is_small_and_complete(self):
        frames = json.loads((ROOT / "assets/hd/avatars/xfs/motion.json").read_text())["frames"]
        self.assertGreater(len(frames), 500)
        for key, rows in frames.items():
            for a, b, c, d, x, y in rows:
                self.assertLess(max(abs(a - 1), abs(b), abs(c), abs(d - 1)), 0.4, key)
                self.assertGreater(a * d - b * c, 0.4, key)

    def test_packages_carry_the_catalogs_and_skip_the_sources(self):
        lines = (ROOT / "export_presets.cfg").read_text().splitlines()
        includes = [line for line in lines if line.startswith("include_filter=")]
        excludes = [line for line in lines if line.startswith("exclude_filter=")]
        self.assertEqual(len(includes), 3)
        for line in includes:
            for name in ("assets/design/*.json", "assets/hd/beta/art.json", "assets/hd/avatars/xfs/*.json"):
                self.assertIn(name, line)
        for line in excludes:
            self.assertIn("assets/design/source/*", line)

    def test_packages_skip_art_the_game_does_not_load(self):
        lines = (ROOT / "export_presets.cfg").read_text().splitlines()
        excludes = [line.split('"')[1].split(",") for line in lines if line.startswith("exclude_filter=")]
        self.assertEqual(len(excludes), 3)
        for patterns in excludes:
            self.assertLessEqual(NOT_PACKED, set(patterns))

    def test_large_sheets_are_packed_with_loss(self):
        """Sem perdas, estas folhas somavam 450 dos 681 MB do pacote (ADR-188).

        As faixas Idle são lidas a cada troca na sala e ficam sem perdas, que é mais rápido.
        """
        for folder in ("assets/hd/beta/mobiles", "assets/hd/avatars/xfs"):
            for path in sorted((ROOT / folder).rglob("*.png")):
                if "source" in path.relative_to(ROOT / folder).parts or path.stat().st_size <= 200 * 1024:
                    continue
                with self.subTest(path.relative_to(ROOT).as_posix()):
                    settings = Path(str(path) + ".import").read_text()
                    if path.name.startswith("Idle"):
                        self.assertIn("compress/mode=0\n", settings)
                        continue
                    self.assertIn("compress/mode=1\n", settings)
                    self.assertIn("compress/lossy_quality=0.9\n", settings)


if __name__ == "__main__":
    unittest.main()
