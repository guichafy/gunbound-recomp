"""Redesenha as peças retas da interface (ADR-176): `python3 interface.py [grupo...]`."""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
from cenario import costura
from folhas import CATALOGO, escreve
from vetor import *

HUD = "assets/xfs/hud/Native%s.png"
GUARDA = RAIZ / "assets/design/source/folhas/simbolos"


def original(caminho):
    return np.asarray(Image.open(RAIZ / caminho).convert("RGBA"))


def gerado(caminho):
    """Arte gerada de onde saem letras e ícones; a cópia não muda ao regravar."""
    copia = GUARDA / (caminho.replace("assets/", "").replace("/", "_")[:-4] + ".webp")
    if not copia.exists():
        dados = json.loads(CATALOGO.read_text())["assets"]
        GUARDA.mkdir(parents=True, exist_ok=True)
        Image.open(RAIZ / dados[caminho]["file"]).convert("RGBA").save(copia, lossless=True, method=6)
    return np.asarray(Image.open(copia).convert("RGBA"))


# ------------------------------------------------------------------ batalha

def rodape():
    o, n = original(HUD % "Footer"), gerado(HUD % "Footer")
    t = Tela(800, 44)
    t.pinta(t.caixa(0, 0, 800, 44), "001010")
    trecho(t, 0, 129, "1861a4", ("62a1de", "397dbd"), 44, divisa="001010")
    trecho(t, 132, 166, "31a5de", ("c5e6f6", "7bcaf6"), 44, divisa="001010")
    trecho(t, 169, 654, "1861a4", ("62a1de", "397dbd"), 44, divisa="001010")
    trecho(t, 657, 722, "087db4", ("62c2ee", "2995cd"), 44, divisa="001010")
    trecho(t, 790, 800, "0089c5", ("62c2ee", "2995cd"), 44)
    for x, coluna, escuro, claro in ((7, 13, "206d9c", "94d2f6"), (48, 54, "206d9c", "94d2f6"), (89, 95, "ac6908", "ffde8b")):
        tecla(t, (x, 7, x + 33, 39), o, 28, coluna)
        lampada(t, x + 9, 11, True, claro, escuro)
        pega(t, n, x + 3, 19, x + 31, 36)
    pega(t, n, 138, 4, 160, 21, escuro=70)
    cava(t, 135, 23, 163, 37, "003041", "08557b", "83c6e6", aba=1.0, raio=1.0)
    t.pinta(t.caixa(136, 24, 162, 36, 0.6), t.vertical([(24, "00585c"), (26, "007173"), (36, "007a7c")]))
    vidro = np.array(Image.fromarray(o[25:35, 137:161]).resize((72, 30), Image.NEAREST))
    vidro[..., 3] = np.where(np.abs(vidro[..., :3].astype(int) - cor("29898b")).sum(-1) < 12, 255, 0)
    t.cola(vidro, 137, 25)
    cava(t, 243, 12, 645, 36, "000808", "00407b", "3179bd", aba=2.0, raio=0.6)
    for x in (344, 445, 546):
        for pontos in (((x - 3, 6), (x + 3, 6), (x, 10.6)), ((x - 3, 42.4), (x + 3, 42.4), (x, 37.8))):
            meio = sum(p[1] for p in pontos) / 3
            dentro = [(x + (a - x) * 0.55, meio + (b - meio) * 0.55) for a, b in pontos]
            t.pinta(t.poligono(pontos), "000808")
            t.pinta(t.poligono(dentro), "a4dcfb")
    tecla(t, (671, 7, 709, 39), o, 30, 678)
    pega(t, n, 677, 9, 703, 38, escuro=70)
    # faixa de perigo
    t.pinta(t.caixa(722, 0, 790, 44), "001010")
    faixa = t.caixa(724, 1, 788, 31)
    t.pinta(faixa, "004839")
    for k in range(-1, 5):
        b = 731 + 20 * k
        t.pinta(t.poligono([(b + 9, 1), (b + 19, 1), (b - 11, 31), (b - 21, 31)]) * faixa, t.vertical([(1, "fff2bd"), (3.5, "ffd924"), (6, "ffd200"), (31, "f4c200")]))
    t.pinta(t.caixa(786.5, 1, 788, 31), "000000", 0.35)
    t.pinta(t.caixa(724, 1, 725.2, 31), "ffffff", 0.35)
    t.pinta(t.caixa(723, 31, 789, 44, 0.6), t.vertical([(31.5, "ffffff"), (32.6, "ffe04a"), (34, "ffd200"), (41, "ffc800"), (43.2, "c08a00")]))
    t.pinta(t.caixa(728, 32, 733, 43, 0.6, 0.35), "ffffff", 0.9)
    t.pinta(t.caixa(783, 32, 789, 44), "0099a4")
    t.pinta(t.caixa(0, 0, 800, 1), "000000")
    return t.rgba()


def cabecalho():
    o, n = original(HUD % "Header"), gerado(HUD % "Header")
    t = Tela(800, 40)
    t.pinta(t.caixa(0, 0, 800, 38), "000c10")
    for x0, x1, base in ((0, 62, "1861a4"), (65, 318, "087db4"), (480, 737, "087db4"), (740, 800, "1861a4")):
        t.pinta(t.caixa(x0, 0, x1, 37), t.vertical([(0, mistura(base, "ffffff", 0.14)), (2.5, base), (34, base), (35.6, mistura(base, "000000", 0.25)), (36.6, mistura(base, "000000", 0.55))]))
        t.pinta(t.caixa(x0, 0, x0 + 0.8, 36), "ffffff", 0.22)
        t.pinta(t.caixa(x1 - 0.8, 0, x1, 36), "000000", 0.2)
    t.pinta(t.caixa(321, 0, 477, 37), t.vertical([(y + 0.5, o[y, 330]) for y in range(37)]))
    for x in (62, 318, 477, 737):
        t.pinta(t.caixa(x, 0, x + 3, 38), "002429")
    tecla(t, (12, 4, 50, 32), o, 20, 20)
    pega(t, n, 15, 2.2, 47, 32, escuro=70)
    tecla(t, (751, 4, 789, 32), o, 20, 758)
    pega(t, n, 755, 5, 785, 32, escuro=70)
    # vento: moldura, janela e barra
    t.pinta(t.caixa(121.5, 4, 299, 31), "000000")
    t.pinta(t.caixa(122, 5, 298, 30), t.vertical([(y + 0.5, o[y, 200]) for y in range(5, 30)]))
    t.pinta(t.caixa(74, 0, 122, 37), "000000")
    t.pinta(t.caixa(75, 0, 122, 37), t.vertical([(0, "2870bc"), (12, "3981cd"), (20, "3175bd"), (30, "245a9c"), (37, "143064")]))
    t.pinta(t.caixa(75, 0, 76, 37), "a4b6ff")
    t.pinta(t.caixa(121, 0, 122, 37), "20386c")
    t.pinta(t.caixa(80.6, 2.4, 116.4, 32.8, 5.6), "8fa4ff")
    t.pinta(t.caixa(80.6, 1.8, 115.8, 31.8, 5.6), "24407c")
    t.pinta(t.caixa(81.6, 2.8, 115.2, 31.8, 4.8), "000000")
    dentro = t.caixa(83, 4.2, 113.8, 30.6, 3.6)
    t.pinta(dentro, "ffffff")
    borda = dentro - cv2.GaussianBlur(np.roll(np.roll(dentro, 7, 0), 7, 1), (0, 0), 5)
    t.pinta(np.clip(borda, 0, 1) * dentro, "5c6068", 1.0)
    for pontos in ([(94.4, 3.2), (102.6, 3.2), (98.5, 7.8)], [(94.4, 31.2), (102.6, 31.2), (98.5, 26.6)], [(82, 13.2), (82, 21.6), (86.8, 17.4)], [(115, 13.2), (115, 21.6), (110.2, 17.4)]):
        cx, cy = np.mean(pontos, axis=0)
        t.pinta(t.poligono(pontos), "200000")
        t.pinta(t.poligono([(cx + (x - cx) * 0.62, cy + (y - cy) * 0.62) for x, y in pontos]), "ff1410")
    # casas do relógio
    cava(t, 349, 5, 450, 31, "000000", "626162", "c5c6c5", aba=1.0, raio=0.6)
    for x in range(350, 450, 20):
        casa = t.caixa(x, 6, x + 19, 30, 0.5)
        t.pinta(casa, t.vertical([(y + 0.5, o[y, 360]) for y in range(6, 30)]))
        t.pinta(casa * np.clip(1 - ((np.arange(t.w * 3) + 0.5) / 3 - x) / 4, 0, 1)[None], "101010", 0.75)
    # casas de item
    for i in range(6):
        x = 501 + 36 * i
        if i:
            t.pinta(t.caixa(x - 2, 17, x + 2, 20), "000000")
        t.pinta(t.caixa(x, 3, x + 35, 34, 1.4), "000000")
        t.pinta(t.caixa(x + 1, 4, x + 34, 33, 0.8), t.vertical([(4, "00222f"), (8, "003041"), (33, "003648")]))
    pega(t, n, 485, 3, 500.4, 14, escuro=80)
    pega(t, n, 716.4, 3, 733, 14, escuro=80)
    return t.rgba()


def quadros(caminho, larg, desenha):
    o, n = original(caminho), gerado(caminho)
    saida = []
    for i in range(o.shape[1] // larg):
        t = Tela(larg, o.shape[0])
        desenha(t, o[:, i * larg:(i + 1) * larg], n[:, i * larg * 3:(i + 1) * larg * 3], i)
        saida.append(t.rgba())
    return np.hstack(saida)


def tiro(t, o, n, i):
    d = 1 if i == 2 else 0
    amarelo = o[28, 8, 0] > 200
    tecla(t, (1, 1, 34, 33), o, 28, 7, contorno=False)
    base = o[28, 7, :3]
    lampada(t, 10 + d, 5 + d, i == 4, mistura(base, "ffffff", 0.55), mistura(base, "4a2800" if amarelo else "000000", 0.45))
    pega(t, n, 3, 12 + d, 32, 31)


def atalho(x):
    """Tecla de atalho: o ícone é o mesmo do cabeçalho, já com contorno."""
    icone = gerado(HUD % "Header")[2 * 3:32 * 3, x * 3:(x + 38) * 3]

    def desenha(t, o, _n, i):
        tecla(t, (1, 1, 39, 29), o, 16, 7, contorno=False)
        marca = simbolos(icone, (3, 0.2, 35, 30), 70)
        t.cola(marca, 2 if i == 2 else 1, 0 if i == 2 else -1)
    return desenha


def ouro():
    """Painel roxo do ouro: a pintura gerada, sem os restos escuros na janela."""
    o, n = original(HUD % "GoldPanel"), gerado(HUD % "GoldPanel")
    limpo = (n[..., 3] > 250) & (n[..., 2] > 112) & (n[..., 2].astype(int) > n[..., 1].astype(int) + 14)
    limpo = cv2.erode(limpo.astype(np.uint8), np.ones((3, 3), np.uint8), borderValue=1) > 0
    t = Tela(156, 37)
    t.pinta(np.ones(limpo.shape, np.float32), cv2.inpaint(n[..., :3].copy(), (~limpo).astype(np.uint8), 5, cv2.INPAINT_TELEA))
    cava(t, 28, 5, 129, 31, "000000", "4a0088", "efd4f8", aba=1.0, raio=1.0)
    t.fura(t.caixa(28, 5, 129, 31, 1.0))
    return t.rgba()


def movimento(nome, janela):
    o, n = original(HUD % nome), gerado(HUD % nome)
    h, w = o.shape[:2]
    t = Tela(w, h)
    t.pinta(t.caixa(0, 0, w, h), t.vertical([(y + 0.5, o[y, 4]) for y in range(h)]))
    x0, y0, x1, y1 = janela
    cava(t, x0, y0, x1, y1, "003041", "0024a4", "62badd", aba=1.4, raio=0.6)
    pega(t, n, 14, y0 - 3, x0 - 3, h, escuro=80)
    return t.rgba()


# -------------------------------------------------------------- lobby e sala

LOBBY, SALA = "assets/classic/lobby/", "assets/classic/room/"
LOJA = "assets/xfs/shop/"
CASCO = SALA + "settings/room_footer_shell_clear.png"


def porta(t, q, d=0):
    """Porta do EXIT, com as cores do próprio quadro original."""
    c = lambda x, y: q[y + d, x + d, :3]
    t.pinta(t.caixa(17 + d, 12 + d, 34 + d, 31 + d, 1.6), c(17, 20))
    t.pinta(t.caixa(18.3 + d, 13.3 + d, 32.7 + d, 29.7 + d, 0.6), c(31, 15))
    t.pinta(t.poligono([(18.3 + d, 13.3 + d), (28 + d, 14.4 + d), (28 + d, 29.7 + d), (18.3 + d, 29.7 + d)]), c(24, 16))
    t.pinta(t.caixa(20 + d, 14.6 + d, 21.1 + d, 28.6 + d, 0.4), "ffffff")
    t.pinta(t.caixa(23 + d, 19 + d, 25 + d, 24 + d, 0.2), "ffffff")
    t.pinta(t.caixa(25.8 + d, 19 + d, 27.8 + d, 24 + d, 0.2), "ffffff")
    t.pinta(t.poligono([(28 + d, 17.4 + d), (32.6 + d, 21.5 + d), (28 + d, 25.6 + d)]), c(30, 21))


def grande(caminho, saida=False, vazio=False):
    casco = original(CASCO)

    def desenha(t, o, n, i):
        q, d = casco[:, i * 107:(i + 1) * 107], int(i == 2)
        moldura_grande(t, q, d)
        caixa = (9 + d, 9 + d, 98 + d, 35 + d)
        pilula(t, q, caixa, 50, painel=5.5, raio=5, aro=2, faixa=5)
        if saida:
            porta(t, o, d)
        if not vazio:
            t.cola(simbolos(n, (35.5 + d if saida else caixa[0] + 1.2, caixa[1] + 1, caixa[2] - 1.5, caixa[3] - 0.6), resto=50))
    return lambda: quadros(caminho, 107, desenha)


def pequeno(caminho, larg, coluna, sombreado=True, escuro=100, base=None, **k):
    def desenha(t, o, n, i):
        if base:  # o texto cobre a coluna medida: usa a pílula irmã
            o = original(base)[:, i * larg:(i + 1) * larg]
        caixa = face(o, coluna, o.shape[0] // 2)
        if sombreado:
            sombra(t, caixa, 4.5)
        pilula(t, o, caixa, coluna, **k)
        t.cola(simbolos(n, (caixa[0] + 3, caixa[1] + 1, caixa[2] - 3, caixa[3] - 1), escuro))
    return lambda: quadros(caminho, larg, desenha)


def contorna(t, novo, claro, grosso, tinta="000000"):
    """Figura colorida com contorno preto de largura única."""
    n, rot, dados, _ = cv2.connectedComponentsWithStats(claro.astype(np.uint8), connectivity=4)
    maior = 1 + int(np.argmax(dados[1:, cv2.CC_STAT_AREA]))
    figura = (cv2.GaussianBlur((rot == maior).astype(np.float32), (0, 0), 2) > 0.5).astype(np.uint8)
    contornos, _ = cv2.findContours(figura, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
    cheia = cv2.drawContours(np.zeros_like(figura), contornos, -1, 1, cv2.FILLED)
    longe = cv2.GaussianBlur(cv2.distanceTransform(1 - cheia, cv2.DIST_L2, 5), (0, 0), 1.2)
    t.pinta(np.clip(grosso * ESCALA + 0.5 - longe, 0, 1), tinta)
    macio = np.clip(cv2.GaussianBlur(figura.astype(np.float32), (0, 0), 0.8) * 1.6 - 0.3, 0, 1)
    t.pinta(macio, espalha(novo[..., :3], cv2.erode(figura, np.ones((3, 3), np.uint8)) > 0).astype(np.float32))


def placa(time):
    """Placa do jogador: faixa listrada, letra do time e sirene."""
    caminho = SALA + f"reference/room_team_{time}.png"
    o, n = original(caminho), gerado(caminho)
    h = o.shape[0]
    d, b = h - 71, time == "b"
    viva, escura, luz_, brilho, fim = (("ffd200", "004839", "ffff00", "ffea8b", "0099a4") if b else ("00e2ff", "003862", "7dffff", "9cffff", "006dcd"))
    fase = 86 if b else 85
    t = Tela(127, h)
    t.pinta(t.caixa(0, 26 + d, 127, 71 + d, 1.6), "003041")
    faixa = t.caixa(2, 28 + d, 125, 38 + d, 0.6)
    t.pinta(faixa, t.vertical([(28 + d, luz_), (30.5 + d, viva), (38 + d, viva)]))
    for k in range(-4, 4):
        x = fase + d + 20 * k - 28 - d
        t.pinta(t.poligono([(x, 28 + d), (x - 9, 28 + d), (x - 19, 38 + d), (x - 10, 38 + d)]) * faixa, escura)
    t.pinta(t.caixa(2, 38 + d, 125, 69 + d, 0.8), t.vertical([(38.6 + d, "ffffff"), (39.8 + d, mistura(viva, "ffffff", 0.25)), (42 + d, viva), (66 + d, viva), (68.4 + d, mistura(viva, fim, 0.6))]))
    t.pinta(t.caixa(123.8, 39.4 + d, 125, 69 + d), fim)
    t.pinta(t.caixa(7, 39.5 + d, 15, 68 + d, 1.0), brilho)
    t.pinta(t.caixa(8, 39.5 + d, 13, 68 + d, 0.8), "ffffff")
    # sirene
    meio, y = 115, 22 + d
    t.pinta(t.elipse(meio - 9.6, y - 0.6, meio + 9.6, y + 18.6) * t.caixa(0, 0, 127, y + 10.4), "000814")
    t.pinta(t.elipse(meio - 8.2, y + 0.8, meio + 8.2, y + 17.2) * t.caixa(0, 0, 127, y + 9.4), t.horizontal([(meio - 8, "006d9c"), (meio - 4, "00557b"), (meio + 2, "002c52"), (meio + 8, "001031")]))
    t.pinta(t.elipse(meio - 5.6, y + 2.4, meio - 1.6, y + 6.4, 0.5), "8fe0ff", 0.75)
    linha = 34 + d
    t.pinta(t.caixa(meio - 10, y + 9, meio + 10, y + 17.2, 1.0), "000814")
    t.pinta(t.caixa(meio - 9, y + 10, meio + 9, y + 16.4, 0.6), t.horizontal([(x + 0.5, o[linha, x]) for x in range(106, 124)]))
    # letra
    r = n[: (35 + d) * 3, : 39 * 3].astype(np.int32)
    claro = np.zeros(n.shape[:2], bool)
    claro[: (35 + d) * 3, : 39 * 3] = (r[..., :3].max(-1) > 74) & (r[..., 3] > 200)
    contorna(t, n, claro, 1.7)
    return t.rgba()


def estado():
    """Abas READY/RESULT e as duas vazias."""
    caminho = SALA + "status/room_status.png"

    def desenha(t, o, n, i):
        t.pinta(t.caixa(0, 0, 19, 48, 9.2), "000000")
        t.pinta(t.caixa(0, 38, 19, 40), "000000")
        base = [(x + 0.5, o[36, x]) for x in range(1, 18) if i < 2 or not 5 < x < 14]
        dentro = t.caixa(1.3, 1.3, 17.7, 47, 7.8) * t.caixa(0, 0, 19, 38.8)
        t.pinta(dentro, t.horizontal(base))
        t.pinta(dentro * (1 - t.caixa(2.8, 3, 19, 48, 7)), "ffffff", 0.35)
        if i > 1:
            marca = simbolos(n, (4.2, 1.2, 15.4, 38.6), 70, margem=-99) if i == 2 else simbolos(n, (3, 1.5, 16.5, 38), 70, margem=0)
            t.cola(marca)
    return quadros(caminho, 19, desenha)


def chave():
    caminho = SALA + "status/room_master_key.png"
    n = gerado(caminho)
    t = Tela(22, 13)
    contorna(t, n, (n[..., 0] > 120) & (n[..., 3] > 200), 1.0, "2c1400")
    return t.rgba()


def rolagem(sentido, estado_, caminho=None):
    """Setas das listas: pílula com três divisas."""
    o = original(caminho or SALA + f"reference/room_item_{sentido}_{estado_}.png")
    t = Tela(o.shape[1], 48)
    t.pinta(t.caixa(0, 0, 16, 48, 5.2), "003041")
    t.pinta(t.caixa(0.5, 0.5, 15.5, 47.5, 4.8), "d5ffff")
    miolo = t.caixa(2, 2, 14, 46, 4.2)
    t.pinta(miolo, t.vertical([(y + 0.5, o[y, 8]) for y in (2, 3, 4, 6, 10)] + [(y + 0.5, o[y, 8]) for y in (40, 43, 44, 45)]))
    lado = (np.arange(t.w * 3) + 0.5) / 3
    t.pinta(miolo * np.clip(1 - (lado - 2) / 2.4, 0, 1)[None], o[10, 2])
    t.pinta(miolo * np.clip(1 - (14 - lado) / 2.4, 0, 1)[None], o[10, 13])
    divisa, fundo = o[18 if sentido == "up" else 21, 3, :3], "0059a4" if estado_ != 2 else "ffffff"
    for k in range(3):
        if sentido == "up":
            y = 15 + 6.5 * k
            pontos = [(3.4, y + 4.6), (8, y), (12.6, y + 4.6)]
        else:
            y = 33 - 6.5 * k
            pontos = [(3.4, y - 4.6), (8, y), (12.6, y - 4.6)]
        t.pinta(t.traco([(a, b + 1.4) for a, b in pontos], 1.5) * miolo, fundo, 0.8)
        t.pinta(t.traco(pontos, 1.7) * miolo, divisa)
    return t.rgba()


def redondo(nome):
    """Setas do mapa: disco limpo, sem o laranja da tela nos cantos."""
    def desenha(t, _o, n, i):
        t.cola(np.dstack([n[..., :3], np.full(n.shape[:2], 255, np.uint8)]))
        fora = 1 - t.elipse(0.2, 0.2, 27.8, 27.8)
        t.fura(fora)
        anel = t.elipse(0.2, 0.2, 27.8, 27.8) - t.elipse(1.8, 1.8, 26.2, 26.2)
        t.pinta(np.clip(anel, 0, 1), "000000")
    return lambda: quadros(SALA + nome, 28, desenha)


def painel(t, x0, y0, x1, y1, faixa=None):
    """Painel azul das telas: contorno preto, brilho em cima e sombra embaixo."""
    t.pinta(t.caixa(x0, y0, x1, y1, 8.4), "000000")
    x0, y0, x1, y1 = x0 + 2, y0 + 2, x1 - 2, y1 - 2
    corpo = t.caixa(x0, y0, x1, y1, 6.8)
    t.pinta(corpo, "0089c5")
    if faixa:
        t.pinta(corpo * t.caixa(x0, y0, x1, faixa), "08ced5")
    h, w = t.px.shape[:2]
    yy, xx = (np.mgrid[0:h, 0:w].astype(np.float32) + 0.5) / 3
    dentro = cv2.distanceTransform((corpo > 0.5).astype(np.uint8), cv2.DIST_L2, 5) / 3
    gx, gy = cv2.Sobel(cv2.GaussianBlur(dentro, (0, 0), 2), cv2.CV_32F, 1, 0), cv2.Sobel(cv2.GaussianBlur(dentro, (0, 0), 2), cv2.CV_32F, 0, 1)
    luz_ = (gx + gy) / np.maximum(np.hypot(gx, gy), 1e-3)
    borda = np.clip(1 - dentro / 2.4, 0, 1) * corpo
    t.pinta(borda * np.clip(luz_, 0, 1), "b8f2f4" if faixa else "a4dcf4", 0.95)
    t.pinta(borda * np.clip(-luz_, 0, 1), "0030a4", 0.95)
    if faixa:
        t.pinta(t.caixa(x0, faixa, x1, faixa + 3), "003041")
        t.pinta(t.caixa(x0 + 1, faixa + 3, x1 - 1, faixa + 3.8), "ffffff", 0.18)


def poco(t, x0, y0, x1, y1, raio):
    t.pinta(t.caixa(x0, y0, x1, y1, raio), "000000")
    t.pinta(t.caixa(x0 + 1, y0 + 1, x1 - 1, y1 - 1, max(0.6, raio - 1)), t.vertical([(y0, "00222f"), (y0 + 5, "003041"), (y1, "003041")]))


def recorte(t, n, x0, y0, x1, y1, suave=1.0, disco=False):
    m = t.elipse(x0, y0, x1, y1) if disco else t.caixa(x0 + suave, y0 + suave, x1 - suave, y1 - suave, 1, suave / 2)
    t.pinta(m, n[..., :3].astype(np.float32))


def sala():
    o, n = original(SALA + "back.png"), gerado(SALA + "back.png")
    t = Tela(800, 600)
    paineis = ((21, 3, 779, 351), (21, 356, 501, 545), (505, 356, 779, 545))
    fundo = n[..., :3].copy()
    sujo = np.zeros(fundo.shape[:2], np.uint8)
    for x0, y0, x1, y1 in paineis:
        sujo[max(0, y0 * 3 - 6):y1 * 3 + 6, x0 * 3 - 6:x1 * 3 + 6] = 1
    # em volta dos painéis o cenário vem do original, que é limpo até a borda
    caixas = np.zeros((600, 800), np.uint8)
    for x0, y0, x1, y1 in paineis:
        caixas[y0:y1, x0:x1] = 1
    base = o[..., :3].copy()
    base[cv2.erode(caixas, np.ones((31, 31), np.uint8)) > 0] = 128
    base = cv2.inpaint(base, caixas, 3, cv2.INPAINT_TELEA)
    peso = cv2.GaussianBlur(sujo.astype(np.float32), (0, 0), 2)[..., None]
    fundo = fundo * (1 - peso) + cv2.resize(base, (2400, 1800), interpolation=cv2.INTER_CUBIC).astype(np.float32) * peso
    t.pinta(np.ones(sujo.shape, np.float32), fundo.astype(np.float32))
    painel(t, *paineis[0], faixa=35)
    painel(t, *paineis[1])
    painel(t, *paineis[2])
    # cabeçalho
    poco(t, 40, 10, 277, 31, 1.2)
    bisel(t, (44, 13, 84, 28), o, 22, 60, raio=1.6, niveis=2)
    poco(t, 280, 10, 358, 31, 1.2)
    poco(t, 564, 10, 759, 31, 1.2)
    recorte(t, n, 284, 12, 300, 29)
    recorte(t, n, 363.4, 9.8, 384.6, 31.2, disco=True)
    recorte(t, n, 537.4, 9.8, 558.6, 31.2, disco=True)
    # casas dos jogadores
    for x in (38, 177, 496, 635):
        for y in (61, 213):
            t.pinta(t.caixa(x, y, x + 127, y + 129, 3.4), "0a9ad2")
            t.pinta(t.caixa(x, y, x + 126, y + 128, 3.4), "005094")
            t.pinta(t.caixa(x + 1, y + 1, x + 126, y + 128, 3.0), "0081bd")
            t.pinta(t.caixa(x + 1, y + 1, x + 126, y + 128, 3.0) - t.caixa(x + 3, y + 3, x + 128, y + 130, 3.0, 0.5) * t.caixa(x + 1, y + 1, x + 126, y + 128, 3.0), "00629c", 0.6)
    # cartão do mapa
    t.pinta(t.caixa(312, 41, 488, 343, 5.4), "000000")
    t.pinta(t.caixa(313, 42, 487, 342, 4.6), "003041")
    bisel(t, (317, 47, 483, 219), o, 135, 360, fundo="ee9941", raio=4.0, niveis=3)
    vermelho = (np.abs(o[..., :3].astype(int) - cor("b43839").astype(int)).sum(-1) < 40).astype(np.uint8)
    q, _, dados, _ = cv2.connectedComponentsWithStats(vermelho, connectivity=8)
    for x, y, w, h, _a in dados[1:]:
        if w > 6 and h > 6 and 317 < x < 483 and 45 < y < 219 and not 110 < y < 136:
            t.pinta(t.caixa(x, y, x + w, y + h, 0.8), "b43839")
            t.pinta(t.caixa(x + 1, y + 1, x + w - 1, y + h - 1, 0.5), "003041")
    t.pinta(t.caixa(333, 78, 467, 134.6, 1.0) - t.caixa(334.4, 79.6, 465.6, 133.4, 0.6), "001822")
    recorte(t, n, 323, 94.8, 346, 118.4, disco=True)
    recorte(t, n, 454.4, 94.8, 477.4, 118.4, disco=True)
    for x in (333, 370, 407, 444):
        for y in (137, 178):
            recorte(t, n, x, y, x + 24, y + 24.5)
    # mensagem, conversa e lista
    t.pinta(t.caixa(35, 360.6, 63, 384, 5), "003041")
    recorte(t, n, 37.5, 363, 61, 382)
    poco(t, 71, 362, 487, 383, 9.5)
    poco(t, 28, 386, 368, 540, 5.5)
    poco(t, 373, 386, 494, 540, 5.5)
    # itens
    for i in range(6):
        x = 523 + 36 * i
        if i:
            t.pinta(t.caixa(x - 2, 378, x + 2, 381), "000000")
        poco(t, x, 364, x + 35, 395, 1.2)
    poco(t, 519, 400, 742, 540, 5.5)
    poco(t, 748, 400, 770, 457, 11)
    poco(t, 748, 483, 770, 540, 11)
    t.pinta(t.traco([(507.6, 381.5), (513.5, 381.5), (513.5, 519.5), (507.6, 519.5)], 0.9), "39b2ee")
    t.pinta(t.traco([(512.4, 382.6), (512.4, 518.4)], 0.8), "0065b4")
    return t.rgba()


def faixa_lisa(caminho):
    """Cabeçalho do painel com as faixas retas do original; letras e ícone por cima."""
    o, n = original(caminho), gerado(caminho).copy()
    chat = o.shape[1] > 400
    coluna = 300 if chat else 170
    alto = 31 * ESCALA if chat else 30 * ESCALA
    y = (np.arange(alto) + 0.5) / ESCALA
    linhas = np.stack([np.interp(y, np.arange(40) + 0.5, o[:40, coluna, c]) for c in range(3)], axis=1)
    x0, x1 = (8 * ESCALA, n.shape[1]) if chat else (0, n.shape[1] - 8 * ESCALA)
    limpo = n.copy()
    limpo[:alto, x0:x1, :3] = linhas[:, None]
    meio = 9 * ESCALA  # abaixo da curva do canto as faixas chegam ao chanfro
    x0, x1 = (3 * ESCALA, n.shape[1]) if chat else (0, n.shape[1] - 5 * ESCALA)
    limpo[meio:alto, x0:x1, :3] = linhas[meio:, None]
    for area in [(15, 8, 49, 31), (54, 9, 164, 31)] if chat else [(14, 5, 39, 31), (41, 9, 144, 31)]:
        solto = n.copy()  # a linha do cabeçalho cruza as letras: solta-as da borda da área
        for x in (area[0], area[2]):
            solto[:alto, (x - 1) * ESCALA:(x + 1) * ESCALA, :3] = 255
        letra = simbolos(solto, area, escuro=88, resto=20, margem=0)
        a = letra[..., 3:].astype(np.float32) / 255
        limpo[..., :3] = np.clip(limpo[..., :3] * (1 - a) + letra[..., :3] * a + 0.5, 0, 255)
    if chat:  # "CH" claro, sem contorno
        c = np.s_[4 * ESCALA:20 * ESCALA, 233 * ESCALA:260 * ESCALA]
        r = n[c][..., :3].astype(np.float32)
        a = np.clip((r[..., :1] - 60) / 90, 0, 1)
        limpo[c][..., :3] = np.clip(limpo[c][..., :3] * (1 - a) + np.array([190, 252, 250]) * a + 0.5, 0, 255)
    return limpo


def fundo_lobby():
    """Cenário também atrás dos botões: o original deixa ali furos que o canto arredondado mostraria."""
    o, n = original(LOBBY + "back.png"), gerado(LOBBY + "back.png").copy()
    sala_ = gerado(SALA + "back.png")
    furo = cv2.dilate(cv2.resize((o[..., 3] < 255).astype(np.uint8), None, fx=ESCALA, fy=ESCALA, interpolation=cv2.INTER_NEAREST), np.ones((13, 13), np.uint8)) > 0
    baixo = np.arange(n.shape[0])[:, None] >= 551 * ESCALA
    peso = cv2.GaussianBlur((furo & baixo).astype(np.float32), (0, 0), 2)[..., None]
    peso[: 551 * ESCALA] = 0
    n[..., :3] = np.clip(n[..., :3] * (1 - peso) + sala_[..., :3] * peso + 0.5, 0, 255)
    n[..., :3] = espalha(n[..., :3], ~(furo & ~baixo))
    n[..., 3] = 255
    return n


def sem_canto(caminho, raio, caixa=None, limpa=None):
    """Mantém a arte e recorta o contorno arredondado com alfa limpo."""
    def faz():
        n = gerado(caminho).copy()
        w, h = n.shape[1] // ESCALA, n.shape[0] // ESCALA
        fora = Tela(w, h).caixa(*(caixa or (0, 0, w, h)), raio)
        n[..., :3] = espalha(n[..., :3], (n[..., 3] > 250) & (fora > 0.99))
        n[..., 3] = np.round(fora * 255)
        return limpa(n) if limpa else n
    return faz


def linhas_retas(n):
    """Lista do EXITEM: as divisões repetem o perfil do original, sem ondular."""
    o = original(LOJA + "store_myavatar/000.png")
    y0, y1, x0, x1 = 298, 400, 20, 194
    y = (np.arange((y1 - y0) * ESCALA) + 0.5) / ESCALA + y0
    tons = np.stack([np.interp(y, np.arange(o.shape[0]) + 0.5, o[:, 100, c]) for c in range(3)], axis=1)
    n[y0 * ESCALA:y1 * ESCALA, x0 * ESCALA:x1 * ESCALA, :3] = np.round(tons)[:, None]
    return n


PASTILHAS = {
    **{LOBBY + f"b_gamelist_{x}.png": (81, 13, {}) for x in ("viewall", "wait")},
    **{LOBBY + f"b_gamelist_{x}.png": (82, 13, {}) for x in ("friend", "directgo")},
    **{LOBBY + f"b_gamelist_{x}.png": (49, 13, {"painel": 7.0}) for x in ("prev", "next")},
    **{SALA + f"status/room_{x}.png": (81, 12, {"painel": 7.0, "sombreado": False}) for x in ("mode", "size", "items")},
    **{SALA + f"status/room_{x}.png": (81, 12, {"painel": 7.0, "sombreado": False, "base": SALA + "status/room_mode.png"}) for x in ("death", "map_side")},
    SALA + "b_ready_solo.png": (81, 12, {"painel": 7.0, "sombreado": False}),
    **{SALA + f"settings/room_settings_{x}.png": (82, 14, {"escuro": 130}) for x in ("ok", "cancel")},
}

GRUPOS = {
    "botoes": {
        CASCO: grande(CASCO, vazio=True),
        **{LOBBY + f"b_gamelist_{x}.png": grande(LOBBY + f"b_gamelist_{x}.png", x == "exit") for x in ("exit", "ranking", "avatar", "create", "join")},
        **{SALA + f"b_ready_{x}.png": grande(SALA + f"b_ready_{x}.png", x == "exit") for x in ("exit", "changeteam", "startgame")},
        **{c: pequeno(c, w, col, **k) for c, (w, col, k) in PASTILHAS.items()},
        **{SALA + f"b_ready_map{x}.png": redondo(f"b_ready_map{x}.png") for x in ("prev", "next")},
    },
    "lobby": {
        LOBBY + "back.png": lambda: costura(fundo_lobby(), 17),
        **{LOBBY + f"{x}.png": (lambda x=x: faixa_lisa(LOBBY + f"{x}.png")) for x in ("chat", "channel")},
    },
    "sala": {
        SALA + "back.png": lambda: costura(sala(), 16),
        SALA + "reference/room_team_a.png": lambda: placa("a"),
        SALA + "reference/room_team_b.png": lambda: placa("b"),
        SALA + "status/room_status.png": estado,
        SALA + "status/room_master_key.png": chave,
        **{SALA + f"reference/room_item_{s}_{i}.png": (lambda s=s, i=i: rolagem(s, i)) for s in ("up", "down") for i in range(4)},
    },
    "loja": {
        **{LOJA + f"b_store_{b}/00{i}.png": sem_canto(LOJA + f"b_store_{b}/00{i}.png", 8.6) for b in ("exit", "buddygame") for i in range(4)},
        **{LOJA + f"b_store_{s}/00{i}.png": (lambda s=s, i=i: rolagem(s, i, LOJA + f"b_store_{s}/00{i}.png")) for s in ("up", "down") for i in range(4)},
        **{LOJA + f"b_store_cashcharge/00{i}.png": sem_canto(LOJA + f"b_store_cashcharge/00{i}.png", 5, (2 + (i == 2), 2 + (i == 2), 52 + (i == 2), 42 + (i == 2))) for i in range(4)},
        LOJA + "store_back/000.png": lambda: costura(gerado(LOJA + "store_back/000.png"), 6),
        LOJA + "store_myavatar/000.png": lambda: linhas_retas(gerado(LOJA + "store_myavatar/000.png").copy()),
    },
    "batalha": {
        HUD % "Footer": rodape,
        HUD % "Header": cabecalho,
        HUD % "Shot1": lambda: quadros(HUD % "Shot1", 35, tiro),
        HUD % "Shot2": lambda: quadros(HUD % "Shot2", 35, tiro),
        HUD % "Shot3": lambda: quadros(HUD % "Shot3", 35, tiro),
        HUD % "Options": lambda: quadros(HUD % "Options", 40, atalho(12)),
        HUD % "Skip": lambda: quadros(HUD % "Skip", 40, atalho(751)),
        HUD % "MoveExpanded": lambda: movimento("MoveExpanded", (74, 8, 476, 22)),
        HUD % "MoveFrame": lambda: movimento("MoveFrame", (74, 5, 476, 13)),
        HUD % "GoldPanel": ouro,
    },
}


def main(pedidos):
    for grupo, pecas in GRUPOS.items():
        if pedidos and grupo not in pedidos:
            continue
        for caminho, desenha in pecas.items():
            pixels = desenha()
            catalogo = json.loads(CATALOGO.read_text())
            escreve(caminho, pixels, ESCALA, catalogo)
            CATALOGO.write_text(json.dumps(catalogo, indent=1, ensure_ascii=False, sort_keys=True) + "\n")
            print(caminho, pixels.shape)


if __name__ == "__main__":
    main(sys.argv[1:])
