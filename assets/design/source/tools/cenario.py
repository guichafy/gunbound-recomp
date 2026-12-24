"""Laterais do cenário para telas mais largas que 4:3 (ADR-175).

  cenario.py refs    folhas com a parte conhecida do cenário e o resto em cinza
  cenario.py montar  encaixa as folhas geradas na beira da tela e grava as tiras

A tela original não muda: cada tira começa onde a imagem de 800 termina.
"""
import json
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
from mapas import ARTE, FOLHAS, RAIZ, gerada

ESCALA = 3
LADO = 268  # colunas nativas de cada lado: cobre até 20:9
FOLHA = (1536, 1024)
LARGO = 900  # colunas nativas que cabem na folha
SAIDA = "assets/hd/beta/art/cenario"
VAZIO = 128
BEIRA = 24  # colunas nativas de dentro da tela guardadas para a costura
CENAS = {
    # Lobby, sala, carregamento e loja mostram o mesmo cenário.
    # cenário: [(imagem, retângulos nativos de interface)], da frente para trás
    "vila": [("classic/lobby/back", [(150, 0, 430, 60), (254, 50, 326, 242), (18, 233, 562, 289), (18, 282, 786, 551), (34, 546, 768, 600)]),
             ("classic/room/back", [(18, 0, 784, 353), (18, 353, 784, 549)])],
}
TEXTO = ("This is a wide background painting for a GunBound-style cartoon artillery game: {tema}. Parts of it are missing and shown as "
         "flat gray (#808080). Paint the missing gray areas so that the whole picture becomes one single continuous background landscape. "
         "Keep every part that is already painted exactly as it is, in the same position, same size, same colors and same light; continue its "
         "shapes, horizon, clouds, rocks, buildings and trees naturally across the {lado} side up to the edge of the picture. Same smooth painted 3D-cartoon style. "
         "Only landscape: no user interface, no panels, no frames, no buttons, no text, no characters. No gray left. Landscape 3:2 image.\n")
TEMA = {"vila": "a snowy mountain village with icy peaks, pale violet sky, turquoise clouds, a purple round house and tall blue trees"}


def cena(nome):
    """Cenário refeito visível (1800×2400×3) e onde ele é conhecido."""
    cor = np.full((600 * ESCALA, 800 * ESCALA, 3), VAZIO, np.uint8)
    sabe = np.zeros(cor.shape[:2], bool)
    for caminho, caixas in CENAS[nome]:
        guarda = FOLHAS / f"simbolos/{caminho.replace('/', '_')}.webp"  # antes da costura
        a = np.asarray(Image.open(guarda if guarda.exists() else RAIZ / f"assets/hd/beta/art/{caminho}.webp").convert("RGBA"))
        livre = a[..., 3] == 255
        for x0, y0, x1, y1 in caixas or []:
            livre[y0 * ESCALA:y1 * ESCALA, x0 * ESCALA:x1 * ESCALA] = False
        novo = livre & ~sabe
        cor[novo], sabe = a[..., :3][novo], sabe | livre
    return cor, sabe


def folha(nome, lado):
    cor, sabe = cena(nome)
    tela = np.full((600 * ESCALA, LARGO * ESCALA, 3), VAZIO, np.uint8)
    mapa = np.zeros(tela.shape[:2], bool)
    dentro = (LARGO - LADO) * ESCALA
    if lado == "esquerda":
        tela[:, LADO * ESCALA:], mapa[:, LADO * ESCALA:] = cor[:, :dentro], sabe[:, :dentro]
    else:
        tela[:, :dentro], mapa[:, :dentro] = cor[:, -dentro:], sabe[:, -dentro:]
    tela[~mapa] = VAZIO
    return tela, mapa


def refs():
    fila = []
    for nome in CENAS:
        for lado in ("esquerda", "direita"):
            chave = f"cenario_{nome}_{lado}"
            tela, _ = folha(nome, lado)
            Image.fromarray(tela).resize(FOLHA, Image.LANCZOS).save(ARTE / f"ref/{chave}.png")
            (ARTE / f"gen/{chave}.txt").write_text(TEXTO.format(tema=TEMA[nome], lado={"esquerda": "left", "direita": "right"}[lado]))
            fila.append(f"{chave} ref/{chave}.png")
    (ARTE / "fila_cenario.txt").write_text("\n".join(fila) + "\n")


def espalhado(campo, peso, sigma):
    """Média do que é conhecido, levada também para onde não há referência."""
    soma = np.dstack([cv2.GaussianBlur(campo[..., i] * peso, (0, 0), sigma) for i in range(campo.shape[2])])
    base = cv2.GaussianBlur(peso, (0, 0), sigma)[..., None]
    return soma / np.maximum(base, 1e-4), np.clip(base * 6, 0, 1)


def encaixa(nome, lado):
    """Leva a folha gerada ao desenho e à cor da beira da tela."""
    alvo, mapa = folha(nome, lado)
    h, w = mapa.shape
    img = np.asarray(Image.open(gerada(f"cenario_{nome}_{lado}")).convert("RGB").resize((w, h), Image.LANCZOS))
    peso = cv2.erode(mapa.astype(np.uint8), np.ones((5, 5), np.uint8), borderValue=1).astype(np.float32)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    dis = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
    for sigma in (60, 24, 12):
        junto = np.where(mapa[..., None], alvo, img)
        a, b = (cv2.GaussianBlur(cv2.cvtColor(i, cv2.COLOR_RGB2GRAY), (0, 0), 3) for i in (junto, img))
        fluxo, forca = espalhado(np.clip(dis.calc(a, b, None), -40, 40), peso, sigma)
        fluxo *= forca
        img = cv2.remap(img, xx + fluxo[..., 0], yy + fluxo[..., 1], cv2.INTER_LANCZOS4, borderMode=cv2.BORDER_REPLICATE)
    saida = img.astype(np.float32)
    for sigma in (70, 14):
        cor, forca = espalhado(alvo.astype(np.float32) - saida, peso, sigma)
        saida = np.clip(saida + cor * forca, 0, 255)
    return (saida + 0.5).astype(np.uint8), alvo, mapa


def montar():
    destino = RAIZ / SAIDA
    destino.mkdir(parents=True, exist_ok=True)
    for nome in CENAS:
        for lado in ("esquerda", "direita"):
            img, _, _ = encaixa(nome, lado)
            tira = img[:, :LADO * ESCALA] if lado == "esquerda" else img[:, -LADO * ESCALA:]
            arquivo = destino / f"{nome}_{lado}.webp"
            Image.fromarray(tira).save(arquivo, quality=94, method=6)
            arquivo.with_name(arquivo.name + ".import").write_text('[remap]\n\nimporter="image"\n')
            dentro = img[:, LADO * ESCALA:(LADO + BEIRA) * ESCALA] if lado == "esquerda" else img[:, -(LADO + BEIRA) * ESCALA:-LADO * ESCALA]
            Image.fromarray(dentro).save(FOLHAS / f"cenario_{nome}_{lado}_beira.webp", quality=96, method=6)
            print(arquivo.name, tira.shape)


def costura(pixels, largo, nome="vila"):
    """Passa da tela para a tira nas últimas `largo` colunas livres de cada lado."""
    saida = pixels.astype(np.float32)
    n = round(largo * ESCALA)
    peso = np.linspace(1, 0, n, dtype=np.float32) ** 1.2
    esquerda, direita = (np.asarray(Image.open(FOLHAS / f"cenario_{nome}_{lado}_beira.webp").convert("RGB"), np.float32) for lado in ("esquerda", "direita"))
    p = peso[None, :, None]
    saida[:, :n, :3] = saida[:, :n, :3] * (1 - p) + esquerda[:, :n] * p
    p = p[:, ::-1]
    saida[:, -n:, :3] = saida[:, -n:, :3] * (1 - p) + direita[:, -n:] * p
    return np.clip(saida + 0.5, 0, 255).astype(np.uint8)


if __name__ == "__main__":
    {"refs": refs, "montar": montar}[sys.argv[1]]()
