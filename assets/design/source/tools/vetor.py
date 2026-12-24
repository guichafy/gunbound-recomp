"""Peças de interface desenhadas como vetor (ADR-176).

O gerador de imagens entorta linhas retas e o recorte automático deixa restos
do fundo nos cantos. Aqui a geometria e as cores saem do original, medidas em
pixels nativos; da arte gerada ficam só letras e ícones.
"""
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).parent))
from mapas import RAIZ
from registro import espalha

ESCALA = 3
FINO = 4  # subamostras por pixel final
LETRA = RAIZ / "assets/design/fonts/Rubik.ttf"


def cor(c):
    if isinstance(c, str):
        return np.array([int(c[i:i + 2], 16) for i in (0, 2, 4)], np.float32)
    return np.asarray(c, np.float32)[:3]


def mistura(a, b, t):
    return cor(a) * (1 - t) + cor(b) * t


def luz(rgb):
    return (np.asarray(rgb, np.float32)[..., :3] * np.array([0.299, 0.587, 0.114], np.float32)).sum(-1)


class Tela:
    """Desenho em coordenadas nativas (com fração), saída 3× com borda suave."""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.px = np.zeros((h * ESCALA, w * ESCALA, 4), np.float32)  # pré-multiplicado, 0..1

    def mascara(self, desenha, sigma=0.0):
        k = ESCALA * FINO
        folga = 0
        im = Image.new("L", (self.w * k, self.h * k), 0)
        desenha(ImageDraw.Draw(im), k)
        m = np.asarray(im.resize((self.w * ESCALA, self.h * ESCALA), Image.BOX), np.float32) / 255
        return cv2.GaussianBlur(m, (0, 0), sigma * ESCALA) if sigma else m

    def caixa(self, x0, y0, x1, y1, r=0.0, sigma=0.0, cantos=None):
        def d(p, k):
            p.rounded_rectangle((x0 * k, y0 * k, x1 * k - 1, y1 * k - 1), max(0.0, r) * k, fill=255, corners=cantos)
        return self.mascara(d, sigma)

    def poligono(self, pontos, sigma=0.0):
        return self.mascara(lambda p, k: p.polygon([(x * k, y * k) for x, y in pontos], fill=255), sigma)

    def traco(self, pontos, grosso, sigma=0.0):
        def d(p, k):
            q = [(x * k, y * k) for x, y in pontos]
            p.line(q, fill=255, width=round(grosso * k), joint="curve")
            g = grosso * k / 2
            for x, y in (q[0], q[-1]):
                p.ellipse((x - g, y - g, x + g, y + g), fill=255)
        return self.mascara(d, sigma)

    def elipse(self, x0, y0, x1, y1, sigma=0.0):
        return self.mascara(lambda p, k: p.ellipse((x0 * k, y0 * k, x1 * k - 1, y1 * k - 1), fill=255), sigma)

    def pinta(self, mascara, tinta, alfa=1.0):
        """`tinta`: cor, ou imagem h×w×3 já no tamanho final."""
        a = (mascara * alfa)[..., None]
        t = np.broadcast_to(cor(tinta), self.px[..., :3].shape) if np.ndim(tinta) < 3 else tinta
        self.px[..., :3] = self.px[..., :3] * (1 - a) + t / 255 * a
        self.px[..., 3:] = self.px[..., 3:] * (1 - a) + a

    def fura(self, mascara):
        self.px *= (1 - mascara)[..., None]

    def cola(self, rgba, x=0, y=0):
        """Imagem 3× (cor não multiplicada) na posição nativa."""
        X, Y = round(x * ESCALA), round(y * ESCALA)
        x0, y0 = max(0, X), max(0, Y)
        x1, y1 = min(self.px.shape[1], X + rgba.shape[1]), min(self.px.shape[0], Y + rgba.shape[0])
        if x1 <= x0 or y1 <= y0:
            return
        t = rgba[y0 - Y:y1 - Y, x0 - X:x1 - X].astype(np.float32) / 255
        s = self.px[y0:y1, x0:x1]
        a = t[..., 3:]
        s[..., :3] = s[..., :3] * (1 - a) + t[..., :3] * a
        s[..., 3:] = s[..., 3:] * (1 - a) + a

    def vertical(self, paradas):
        """Degradê por altura nativa: [(y, cor), ...]."""
        y = (np.arange(self.h * ESCALA) + 0.5) / ESCALA
        ys = [p[0] for p in paradas]
        cs = np.array([cor(p[1]) for p in paradas])
        linha = np.stack([np.interp(y, ys, cs[:, i]) for i in range(3)], axis=1)
        return np.broadcast_to(linha[:, None], self.px[..., :3].shape).astype(np.float32)

    def horizontal(self, paradas):
        x = (np.arange(self.w * ESCALA) + 0.5) / ESCALA
        xs = [p[0] for p in paradas]
        cs = np.array([cor(p[1]) for p in paradas])
        linha = np.stack([np.interp(x, xs, cs[:, i]) for i in range(3)], axis=1)
        return np.broadcast_to(linha[None], self.px[..., :3].shape).astype(np.float32)

    def rgba(self):
        a = self.px[..., 3:]
        c = np.where(a > 1e-4, self.px[..., :3] / np.maximum(a, 1e-4), 0)
        return np.clip(np.dstack([c, a]) * 255 + 0.5, 0, 255).astype(np.uint8)


# ------------------------------------------------------- letras e ícones prontos

def simbolos(novo, area, escuro=100, resto=6, margem=2):
    """Letras e ícones de contorno escuro, sem o fundo do botão.

    `novo`: quadro 3× da arte gerada; `area`: caixa nativa onde procurar.
    """
    h, w = novo.shape[:2]
    x0, y0, x1, y1 = [int(round(v * ESCALA)) for v in area]
    y = luz(novo)
    dentro = np.zeros((h, w), bool)
    dentro[max(0, y0):y1, max(0, x0):x1] = True
    n, rot, dados, _ = cv2.connectedComponentsWithStats(((y < escuro) & dentro).astype(np.uint8), connectivity=8)
    fica = np.zeros((h, w), np.uint8)
    for i in range(1, n):
        a, b, c, d, area_px = dados[i]
        toca = a <= x0 + margem or b <= y0 + margem or a + c >= x1 - margem or b + d >= y1 - margem
        if area_px >= resto * ESCALA and d >= 3 * ESCALA and not toca:
            fica[rot == i] = 1
    contornos, _ = cv2.findContours(fica, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
    cheio = cv2.drawContours(np.zeros((h, w), np.uint8), contornos, -1, 1, cv2.FILLED)
    alfa = np.clip(cv2.GaussianBlur(cheio.astype(np.float32), (0, 0), 1.1) * 2.2 - 0.5, 0, 1)
    tinta = espalha(novo[..., :3], cv2.erode(cheio, np.ones((3, 3), np.uint8)) > 0)
    return np.dstack([tinta, alfa * 255]).astype(np.uint8)


def palavra(texto, alto, peso=700, cor_letra="ffffff", contorno="004883", borda=1.0, espaco=0.0):
    """Palavra na letra do design system, com contorno; altura nativa das maiúsculas."""
    k = ESCALA * FINO
    letra = ImageFont.truetype(str(LETRA), round(alto * k / 0.7))
    letra.set_variation_by_axes([peso])
    b = round(borda * k)
    larguras = [letra.getlength(c) + espaco * k for c in texto]
    w, h = round(sum(larguras)) + 2 * b + 2 * k, round(alto * k) + 2 * b + 2 * k
    camadas = []
    for traço in (b, 0):
        im = Image.new("L", (w, h), 0)
        p, x = ImageDraw.Draw(im), b + k
        for c, largo in zip(texto, larguras):
            p.text((x, h - b - k), c, font=letra, fill=255, anchor="ls", stroke_width=traço)
            x += largo
        camadas.append(np.asarray(im.resize((max(1, w // FINO), max(1, h // FINO)), Image.BOX), np.float32) / 255)
    fora, dentro = camadas
    a = np.maximum(fora, dentro)[..., None]
    rgb = cor(contorno) * (1 - dentro[..., None]) + cor(cor_letra) * dentro[..., None]
    return np.dstack([np.broadcast_to(rgb, (*a.shape[:2], 3)), a * 255]).astype(np.uint8)


# ------------------------------------------------------------------- botões

def face(quadro, coluna, meio):
    """Caixa nativa da parte clara de um botão, medida no original."""
    y = luz(quadro)
    claro_v, claro_h = np.where(y[:, coluna] > 140)[0], np.where(y[meio] > 140)[0]
    return claro_h[0], claro_v[0], claro_h[-1] + 1, claro_v[-1] + 1


def perfil(quadro, coluna, y0, y1):
    return [tuple(int(v) for v in quadro[y, coluna, :3]) for y in range(y0, y1)]


def pilula(t, quadro, caixa, coluna, painel=8.0, raio=4.5, aro=2.0, faixa=5.0, aba=True, brilho=True):
    """Pastilha brilhante: borda clara, aro colorido, abas no meio e miolo claro."""
    x0, y0, x1, y1 = caixa
    p = perfil(quadro, coluna, y0, y1)
    alto, linha = y1 - y0, quadro[min(y0 + 7, quadro.shape[0] - 1), :, :3]
    esq, dir_ = linha[x0 + 3], linha[x1 - 4]
    t.pinta(t.caixa(x0, y0, x1, y1, raio), t.vertical([(y0 + 1, p[0]), (y0 + alto * 0.5, mistura(p[0], p[-1], 0.45)), (y1 - 1, p[-1])]))
    meio = t.vertical([(y0 + aro, p[2]), (y0 + faixa, p[int(faixa) - 1]), (y1 - faixa, p[-int(faixa)]), (y1 - aro, p[-3])])
    lados = t.horizontal([(x0 + 2, esq), (x1 - 2, dir_)])
    x = (np.arange(t.w * ESCALA) + 0.5) / ESCALA
    peso = np.clip(1 - np.minimum(np.abs(x - x0 - aro), np.abs(x1 - aro - x)) / (painel + 3), 0, 1)
    peso = np.where((x < x0) | (x > x1), 0, peso)[None, :, None] * 0.7
    t.pinta(t.caixa(x0 + aro, y0 + aro, x1 - aro, y1 - aro, raio - 1.4), meio * (1 - peso) + lados * peso)
    centro = (y0 + y1) / 2
    miolo = [(y0 + i + 0.5, c) for i, c in enumerate(p) if faixa <= i < alto - faixa]
    if aba:
        claro = quadro[int(centro), :, :3]
        t.pinta(t.caixa(x0 + 0.8, centro - 2.3, x0 + painel + 2, centro + 2.3), t.horizontal([(x0, claro[x0 + 1]), (x0 + painel, claro[x0 + int(painel)])]))
        t.pinta(t.caixa(x1 - painel - 2, centro - 2.3, x1 - 0.8, centro + 2.3), t.horizontal([(x1 - painel, claro[x1 - int(painel) - 1]), (x1, claro[x1 - 2])]))
    t.pinta(t.caixa(x0 + painel, y0 + faixa, x1 - painel, y1 - faixa, 2.6), t.vertical(miolo))
    if brilho:
        t.pinta(t.traco([(x0 + 3.6, y0 + 6.4), (x0 + 4.2, y0 + 4.2), (x0 + 6.6, y0 + 3.2)], 1.3), "ffffff", 0.85)


def sombra(t, caixa, raio, forca=0.75, dx=1.2, dy=1.4, sigma=1.2, tom="002030"):
    x0, y0, x1, y1 = caixa
    t.pinta(t.caixa(x0 - 0.6 + dx, y0 - 0.6 + dy, x1 + 0.8 + dx, y1 + 0.8 + dy, raio + 0.8, sigma), tom, forca)
    t.pinta(t.caixa(x0 - 0.7, y0 - 0.7, x1 + 0.7, y1 + 0.7, raio + 0.7), tom, 0.55)


def moldura_grande(t, quadro, d=0, coluna=50):
    """Corpo dos botões do rodapé: contorno preto, aço azul e cava em volta da face."""
    w, h = t.w, t.h
    p = perfil(quadro, coluna, 0, h)
    lado = quadro[h // 2, :, :3]
    t.pinta(t.caixa(0, 0, w, h, 8.6), "000000")
    corpo = (2, 2, w - 2, h - 2)
    t.pinta(t.caixa(*corpo, 6.8), t.vertical([(2, p[2]), (3.2, p[3]), (5, p[4]), (h - 6, p[h - 6]), (h - 4, p[h - 4]), (h - 2, p[h - 3])]))
    beira = t.caixa(*corpo, 6.8) - t.caixa(3.4, 3.4, w - 3.4, h - 3.4, 5.6)
    x = (np.arange(w * ESCALA) + 0.5) / ESCALA
    lateral = np.clip(1 - np.minimum(x - 2, w - 2 - x) / 5, 0, 1)[None]
    y = ((np.arange(h * ESCALA) + 0.5) / ESCALA)[:, None]
    baixo = np.clip((y - 6) / (h - 14), 0, 1)
    t.pinta(np.clip(beira, 0, 1) * lateral * baixo, lado[2])
    caixa = (9 + d, 9 + d, 98 + d, 35 + d)
    t.pinta(t.caixa(caixa[0] - 1.6, caixa[1] - 0.6, caixa[2] + 1.6, caixa[3] + 1.6, 6.0, 1.1), p[caixa[3]], 0.95)


# --------------------------------------------------------- peças da batalha

def bisel(t, caixa, quadro, linha, coluna, fundo=None, raio=1.6, niveis=5):
    """Placa chanfrada: cada lado repete o degradê medido no original.

    `linha` e `coluna` são posições nativas por onde a borda aparece limpa.
    """
    x0, y0, x1, y1 = [int(v) for v in caixa]
    o = quadro[..., :3].astype(np.float32)
    lados = [o[linha, x0:x0 + niveis], o[linha, x1 - niveis:x1][::-1], o[y0:y0 + niveis, coluna], o[y1 - niveis:y1, coluna][::-1]]
    centro = o[linha, coluna] if fundo is None else cor(fundo)
    h, w = t.px.shape[:2]
    yy, xx = (np.mgrid[0:h, 0:w].astype(np.float32) + 0.5) / ESCALA
    dist = [xx - x0, x1 - xx, yy - y0, y1 - yy]
    soma, total = np.zeros((h, w, 3), np.float32), np.zeros((h, w, 1), np.float32)
    perto = np.minimum.reduce(dist)
    for d, tons in zip(dist, lados):
        cores = np.vstack([tons, centro[None]])
        pos = np.r_[np.arange(niveis) + 0.5, niveis + 1.0]
        camada = np.stack([np.interp(d, pos, cores[:, i]) for i in range(3)], axis=2)
        peso = np.exp(-(d - perto) * 2.2)[..., None]
        soma += camada * peso
        total += peso
    t.pinta(t.caixa(x0, y0, x1, y1, raio), soma / total)


def tecla(t, caixa, quadro, linha, coluna, contorno=True, **k):
    x0, y0, x1, y1 = caixa
    if contorno:
        t.pinta(t.caixa(x0 - 1, y0 - 1, x1 + 1, y1 + 1, 2.4), "000000")
    bisel(t, caixa, quadro, linha, coluna, **k)
    t.pinta(t.traco([(x0 + 1.4, y0 + 4.5), (x0 + 1.5, y0 + 1.5), (x0 + 6, y0 + 1.4)], 0.8), "ffffff", 0.5)


def lampada(t, x, y, acesa, claro, escuro):
    """Luz 15×5 embutida na tecla; `x`, `y` no canto do vidro."""
    t.pinta(t.caixa(x - 1, y - 1, x + 16, y + 6, 0.8), escuro)
    t.pinta(t.poligono([(x + 16, y - 1), (x + 16, y + 6), (x - 1, y + 6), (x, y + 5), (x + 15, y)]), claro)
    t.pinta(t.caixa(x, y, x + 15, y + 5, 1.0), "205d31" if acesa else "1c2024")
    if acesa:
        t.pinta(t.caixa(x + 0.8, y + 0.8, x + 14.2, y + 4.2, 0.8), t.horizontal([(x, "5ae262"), (x + 4, "8bf694"), (x + 11, "8bf694"), (x + 15, "5ae262")]))
        t.pinta(t.caixa(x + 2, y + 1.6, x + 13, y + 2.8, 0.6, 0.25), "e6ffe8", 0.8)
    else:
        t.pinta(t.caixa(x + 0.8, y + 0.8, x + 14.2, y + 4.2, 0.8), t.vertical([(y, "4c5254"), (y + 5, "6e7476")]))


def trecho(t, x0, x1, base, luz_, y1, topo=1, divisa=None):
    """Seção reta de barra: luz no alto, cor chapada e divisa escura à direita."""
    t.pinta(t.caixa(x0, topo, x1, y1), t.vertical([(topo + 0.5, luz_[0]), (topo + 1.6, luz_[1]), (topo + 3.4, base), (y1 - 3, base), (y1, mistura(base, "000000", 0.16))]))
    if divisa is not None:
        t.pinta(t.caixa(x1, 0, x1 + 3, y1), divisa)
        t.pinta(t.caixa(x0, topo + 1, x0 + 0.8, y1), mistura(base, "ffffff", 0.3))
        t.pinta(t.caixa(x1 - 0.8, topo + 1, x1, y1), mistura(base, "000000", 0.22))


def cava(t, x0, y0, x1, y1, fundo, escuro, claro, aba=2.0, raio=1.0):
    """Janela afundada: sombra em cima/à esquerda, luz embaixo/à direita."""
    t.pinta(t.caixa(x0 - aba, y0 - aba, x1 + aba, y1 + aba, raio + aba * 0.6), escuro)
    t.pinta(t.caixa(x0 - aba, y0 - aba, x1 + aba, y1 + aba, raio + aba * 0.6) * t.poligono(
        [(x1 + aba, y0 - aba), (x1 + aba, y1 + aba), (x0 - aba, y1 + aba), (x0, y1), (x1, y0)]), claro)
    t.pinta(t.caixa(x0, y0, x1, y1, raio), fundo)


def pega(t, novo, *area, escuro=100):
    t.cola(simbolos(novo, area, escuro))
