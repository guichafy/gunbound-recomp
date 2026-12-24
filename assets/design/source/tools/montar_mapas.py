"""Costura os recortes do GPT Images e grava o fundo e o chão de cada mundo.

Uso: montar_mapas.py [mundo ...]. Precisa de `mapas.py refs` e da fila pronta.
O alfa do chão é o do original ampliado; a colisão nunca lê estes arquivos.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
from mapas import RAIZ, gerada, janelas_chao, janelas_fundo, mundos, sobre_cinza, vazio
from registro import ajusta_cor, amplia_alfa, espalha, registra, sem_vazio

ESCALA = 2
SAIDA = RAIZ / "assets/hd/beta/maps"


def registra_arquivo(original, novo, tamanho):
    """Cria o .import (o webp vai inteiro no pacote) e a linha do catálogo."""
    from folhas import CATALOGO
    import hashlib
    importa = novo.with_name(novo.name + ".import")
    if not importa.exists():
        importa.write_text('[remap]\n\nimporter="image"\n')
    catalogo = json.loads(CATALOGO.read_text()) if CATALOGO.exists() else {"version": 1, "assets": {}}
    catalogo["assets"][str(original.relative_to(RAIZ))] = {"file": str(novo.relative_to(RAIZ)), "size": list(tamanho), "scale": ESCALA,
                                                           "sha256": hashlib.sha256(original.read_bytes()).hexdigest()}
    CATALOGO.write_text(json.dumps(catalogo, indent=1, ensure_ascii=False, sort_keys=True) + "\n")


def le(caminho):
    return np.asarray(Image.open(caminho).convert("RGB"))


def pena(h, w, livre, margem):
    """Peso que cai a zero nas bordas que têm vizinho."""
    x = np.ones(w, np.float32)
    y = np.ones(h, np.float32)
    rampa = np.linspace(0, 1, margem, dtype=np.float32) ** 2 * (3 - 2 * np.linspace(0, 1, margem, dtype=np.float32))
    if not livre[0]:
        x[:margem] = rampa
    if not livre[2]:
        x[-margem:] = rampa[::-1]
    if not livre[1]:
        y[:margem] = rampa
    if not livre[3]:
        y[-margem:] = rampa[::-1]
    return np.outer(y, x) + 1e-4


def costura(nome, original_rgb, caixas, prefixo, limites, solido=None):
    """`original_rgb`: mundo inteiro sobre cinza. Devolve a área `limites` ampliada."""
    x0, y0, x1, y1 = limites
    soma = np.zeros(((y1 - y0) * ESCALA, (x1 - x0) * ESCALA, 3), np.float32)
    total = np.zeros(soma.shape[:2], np.float32)
    notas = []
    for i, caixa in caixas:
        arquivo = gerada(f"{prefixo}_{nome}_{i}")
        if not arquivo.exists():
            print("FALTA", arquivo.name)
            continue
        w, h = (caixa[2] - caixa[0]) * ESCALA, (caixa[3] - caixa[1]) * ESCALA
        ref = np.asarray(original_rgb(caixa).resize((w, h), Image.BICUBIC))
        nova, nota = registra(ref, le(arquivo))
        notas.append(round(nota, 2))
        peso = None
        if solido is not None:
            peso = np.asarray(solido.crop(caixa).resize((w, h), Image.BILINEAR), np.float32) / 255
            nova = espalha(nova, sem_vazio(nova, peso, 14))
        nova = ajusta_cor(ref, nova, 70 if solido is None else 55, 0.8, peso)
        livre = (caixa[0] <= x0, caixa[1] <= y0, caixa[2] >= x1, caixa[3] >= y1)
        mascara = pena(h, w, livre, round(min(w, h) * 0.09))
        ox, oy = (caixa[0] - x0) * ESCALA, (caixa[1] - y0) * ESCALA
        dx0, dy0 = max(0, ox), max(0, oy)
        dx1, dy1 = min(soma.shape[1], ox + w), min(soma.shape[0], oy + h)
        s = np.s_[dy0 - oy:dy1 - oy, dx0 - ox:dx1 - ox]
        d = np.s_[dy0:dy1, dx0:dx1]
        soma[d] += nova[s].astype(np.float32) * mascara[s][..., None]
        total[d] += mascara[s]
    return np.clip(soma / np.maximum(total, 1e-6)[..., None], 0, 255).astype(np.uint8), notas


def monta(nome, mapa):
    pasta = RAIZ / "assets/xfs/maps" / nome
    destino = SAIDA / nome
    destino.mkdir(parents=True, exist_ok=True)
    bg = Image.open(pasta / "background.png").convert("RGB")
    fg = Image.open(pasta / "foreground.png").convert("RGBA")
    fundo, notas = costura(nome, bg.crop, list(enumerate(janelas_fundo(bg.width))), "bg", (0, 0, bg.width, bg.height))
    Image.fromarray(fundo).save(destino / "background.webp", quality=93, method=6)
    registra_arquivo(pasta / "background.png", destino / "background.webp", bg.size)
    crop = tuple(mapa["crop"])
    caixas = [(i, c) for i, c in enumerate(janelas_chao(crop)) if not vazio(fg, c)]
    chao, notas2 = costura(nome, lambda c: sobre_cinza(fg, c), caixas, "fg", crop, fg.getchannel("A"))
    alfa = amplia_alfa(np.asarray(fg.crop(crop).getchannel("A")), chao.shape[1], chao.shape[0])
    chao = np.dstack([espalha(chao, alfa > 0), alfa])
    Image.fromarray(chao, "RGBA").save(destino / "foreground.webp", quality=93, method=6, exact=True)
    registra_arquivo(pasta / "foreground.png", destino / "foreground.webp", (crop[2] - crop[0], crop[3] - crop[1]))
    print(nome, "fundo", fundo.shape[1::-1], notas, "chao", chao.shape[1::-1], notas2, flush=True)


if __name__ == "__main__":
    for nome, mapa in mundos().items():
        if len(sys.argv) == 1 or nome in sys.argv[1:]:
            monta(nome, mapa)
