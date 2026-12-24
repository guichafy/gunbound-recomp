"""Prepara os recortes dos 11 mundos e a fila do GPT Images.

`refs` grava as referências e os prompts das visões gerais e dos recortes.
`fila geral|tiles` imprime as linhas para o gerador (nome ref1 ref2).
As janelas têm sobreposição: `montar_mapas.py` registra e costura.
"""
import json
import sys
from pathlib import Path

from PIL import Image

RAIZ = Path(__file__).resolve().parents[4]
ARTE = RAIZ / ".tools/arte"
FOLHAS = RAIZ / "assets/design/source/folhas"


def gerada(chave):
    """Folha do GPT Images: a recém-gerada ou a guardada no repositório."""
    nova = ARTE / f"gen/{chave}.png"
    return nova if nova.exists() else FOLHAS / f"{chave}.webp"
CINZA = (128, 128, 128)

TEMA = {
    "cave": ("giant pink gum-and-teeth jaw pieces: glossy gums, ivory teeth, horns", "an underground cave with a green snail-pipe machine on spotted legs, stalagmite pillars, a small bridge and red mud floor"),
    "mos": ("snow with soft blue shading, faceted translucent ice crystals, carved blue stone creature", "a snowy mountain village with ice crystals, white elephant tower, clouds, purple sky"),
    "hok": ("volcanic rock ridge, dark basalt on top glowing into molten orange below", "a lava world under a giant blue sun, dark red night sky, golden dragon ship on the horizon"),
    "metro": ("brass and red copper mechanical arms, gears, springs and pistons", "a dark steampunk palace with a long red-carpet staircase, brass machinery and smoke columns"),
    "candy": ("floating islands with mossy grass tops over sandstone, golden sword hilt, small stone ruins", "a sunny desert coast with a boxing-glove lighthouse, stone snail house, stone bird statue, moon tower and sea"),
    "babo": ("glossy aqua pipeline with navy bands, grass patches around it", "a bright seaside city of aqueducts with a tall trophy fountain, slides, palm trees, clouds and floating islands"),
    "last": ("bony dragon with spread leathery wings, claws and horned head", "a crimson sky with a golden dragon carrying ruined stone temple, golden moons, pink clouds and thorny rocks"),
    "brick": ("brick towers with carved glyph bands, golden smiling frog statues and a stone bridge", "a circular temple wall full of stained-glass windows between red stone columns, light beam in the centre"),
    "kettle": ("floating gray rocks with yellow-green swirl caps", "a surreal warm sunset with a green furry one-eyed tower creature, wooden peaks and winding gray roads"),
    "star": ("a carved wooden toy pirate ship with cannons, chain, star drums and an arch of colored candies", "a starry night over a fantasy town with observatory castle on a floating cliff, falling stars, moon and flying ship"),
    "facky": ("riveted wooden and steel platform holding an orange star-printed cone with a chrome tip", "an orange-lit valley with a pipe-covered castle machine, striped mountains, bushes and small robots"),
}


def mundos():
    vistos = {}
    for mapa in json.loads((RAIZ / "assets/xfs/maps/catalog.json").read_text())["maps"]:
        vistos.setdefault(mapa["mask"].split("/")[-2], mapa)
    return vistos


def janelas_fundo(lado):
    j = round(lado * 0.555)
    return [(x, y, x + j, y + j) for y in (0, lado - j) for x in (0, lado - j)]


def janelas_chao(crop):
    """Janelas 3:2 que cobrem a caixa do terreno, com sobreposição de 12%."""
    x0, y0, x1, y1 = crop
    w, h = x1 - x0, y1 - y0
    altura = max(h, 440) if h <= 520 else h / 2 * 1.14
    linhas = [y0] if altura >= h else [y0, y1 - altura]
    if altura >= h:
        linhas = [y0 - (altura - h) / 2]
    largura = altura * 1.5
    n = 1 if largura >= w else 1 + int(-(-(w - largura) // (largura * 0.88)))
    xs = [x0 - (largura - w) / 2] if n == 1 else [x0 + i * (w - largura) / (n - 1) for i in range(n)]
    return [tuple(round(v) for v in (x, y, x + largura, y + altura)) for y in linhas for x in xs]


def sobre_cinza(imagem, caixa):
    tela = Image.new("RGBA", (caixa[2] - caixa[0], caixa[3] - caixa[1]), CINZA + (255,))
    corte = imagem.crop(caixa)
    tela.alpha_composite(corte)
    return tela.convert("RGB")


def vazio(imagem, caixa):
    return imagem.crop(caixa).getchannel("A").getextrema()[1] == 0


COMUM = ("Sharp edges, crisp hand-painted 3D cartoon rendering, rich clean colors, soft global light. "
         "No blur, no pixelation, no noise. Keep the original palette and mood. "
         "Do not add, remove or move any object. No text, no border, no vignette.")


def refs():
    (ARTE / "ref").mkdir(parents=True, exist_ok=True)
    (ARTE / "gen").mkdir(parents=True, exist_ok=True)
    filas = {"geral": [], "tiles": []}
    for nome, mapa in mundos().items():
        pasta = RAIZ / "assets/xfs/maps" / nome
        chao, fundo = TEMA[nome]
        bg = Image.open(pasta / "background.png").convert("RGB")
        fg = Image.open(pasta / "foreground.png").convert("RGBA")

        def grava(chave, imagem, tamanho, texto, extra=""):
            imagem.resize(tamanho, Image.BICUBIC).save(ARTE / f"ref/{chave}.png")
            (ARTE / f"gen/{chave}.txt").write_text(texto + "\n")
            filas["geral" if chave.endswith("_g") else "tiles"].append(f"{chave} ref/{chave}.png{extra}")

        grava(f"bg_{nome}_g", bg, (1254, 1254),
              f"Repaint this exact game background as a high-definition modern version: {fundo}. Strict in-place upgrade: same framing and camera, every object, edge and silhouette stays at exactly the same position and size. {COMUM} Square image.")
        for i, caixa in enumerate(janelas_fundo(bg.width)):
            grava(f"bg_{nome}_{i}", bg.crop(caixa), (1254, 1254),
                  f"Repaint image 1, a tile of a game background ({fundo}), as a high-definition modern version. Strict in-place upgrade: same framing, every object, edge and silhouette of image 1 stays at exactly the same position and size, because the tile will be stitched with its neighbours. Image 2 is the finished repaint of the whole background: match its colors, lighting and materials exactly, but keep the framing of image 1. {COMUM} Square image.",
                  f" gen/bg_{nome}_g.png")
        x0, y0, x1, y1 = mapa["crop"]
        w, h = x1 - x0, y1 - y0
        largura = max(w, h * 1.5)
        altura = largura / 1.5
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        geral = tuple(round(v) for v in (cx - largura / 2, cy - altura / 2, cx + largura / 2, cy + altura / 2))
        texto_chao = "Keep the flat gray (#808080) empty area as flat gray, with no shadow or glow on it."
        grava(f"fg_{nome}_g", sobre_cinza(fg, geral), (1536, 1024),
              f"Repaint this exact game terrain as a high-definition modern version: {chao}. Strict in-place upgrade: the outline and every shape stay at exactly the same position and size, because it will be cut by the original collision mask. {texto_chao} {COMUM} Landscape 3:2 image.")
        for i, caixa in enumerate(janelas_chao(mapa["crop"])):
            if vazio(fg, caixa):
                continue
            grava(f"fg_{nome}_{i}", sobre_cinza(fg, caixa), (1536, 1024),
                  f"Repaint image 1, a tile of a game terrain ({chao}), as a high-definition modern version. Strict in-place upgrade: same framing, the outline and every shape of image 1 stay at exactly the same position and size, because the tile will be cut by the original collision mask and stitched with its neighbours. Image 2 is the finished repaint of the whole terrain: match its colors, lighting and materials exactly, but keep the framing of image 1. {texto_chao} {COMUM} Landscape 3:2 image.",
                  f" gen/fg_{nome}_g.png")
    for fila, linhas in filas.items():
        (ARTE / f"fila_{fila}.txt").write_text("\n".join(linhas) + "\n")
        print(fila, len(linhas))


if __name__ == "__main__":
    refs()
