"""Encaixa a imagem gerada sobre o original: mesma posição, mesmas massas de cor.

O gerador redesenha o acabamento. A geometria e o clima de cor vêm do original:
alinhamento afim, fluxo óptico limitado e correção de cor só nas baixas
frequências. O alfa é sempre o do original, ampliado.
"""
import cv2
import numpy as np


def cinza(imagem):
    g = cv2.cvtColor(imagem.astype(np.uint8), cv2.COLOR_RGB2GRAY).astype(np.float32)
    media = cv2.GaussianBlur(g, (0, 0), 24)
    desvio = np.sqrt(np.maximum(cv2.GaussianBlur((g - media) ** 2, (0, 0), 24), 16))
    return np.clip((g - media) / desvio * 40 + 128, 0, 255).astype(np.float32)


def semelhanca(a, b, sigma=2.0):
    """Correlação das formas, de -1 a 1, com as duas imagens suavizadas."""
    x = cv2.GaussianBlur(cinza(a), (0, 0), sigma) - 128
    y = cv2.GaussianBlur(cinza(b), (0, 0), sigma) - 128
    return float((x * y).sum() / max(1e-6, np.sqrt((x * x).sum() * (y * y).sum())))


def contraste(imagem, lado=9):
    """Diferença local entre o mais claro e o mais escuro, no canal pior."""
    n = np.ones((lado, lado), np.uint8)
    i = imagem.astype(np.uint8)
    return (cv2.dilate(i, n).astype(np.float32) - cv2.erode(i, n)).max(axis=2)


def liso_do_original(original, gerada, baixo=36, alto=62):
    """Onde o original é liso, fica o original ampliado: nada de enfeite novo."""
    t = np.clip((cv2.GaussianBlur(contraste(original, 15), (0, 0), 3) - baixo) / (alto - baixo), 0, 1)[..., None]
    return np.clip(gerada * t + cv2.GaussianBlur(original, (0, 0), 2.2).astype(np.float32) * (1 - t) + 0.5, 0, 255).astype(np.uint8)


def registra(ref, gerada, limite=14, suave=14, plano=False):
    """`ref` já está no tamanho final; `gerada` é levada a ela.

    `plano`: interface de linhas retas. O fluxo vale só onde há contorno e se
    espalha dali com raio largo, para não ondular as superfícies lisas.
    """
    h, w = ref.shape[:2]
    if gerada.shape[:2] != (h, w):
        gerada = cv2.resize(gerada, (w, h), interpolation=cv2.INTER_LANCZOS4)
    melhor, nota = gerada, semelhanca(ref, gerada)
    k = 0.5 if max(h, w) > 900 else 1.0
    a = cv2.resize(cinza(ref), None, fx=k, fy=k, interpolation=cv2.INTER_AREA)
    b = cv2.resize(cinza(gerada), None, fx=k, fy=k, interpolation=cv2.INTER_AREA)
    m = np.eye(2, 3, dtype=np.float32)
    try:
        _, m = cv2.findTransformECC(a, b, m, cv2.MOTION_AFFINE, (3, 60, 1e-5), None, 9)
        m[:, 2] /= k
        tenta = cv2.warpAffine(gerada, m, (w, h), flags=cv2.INTER_LANCZOS4 | cv2.WARP_INVERSE_MAP, borderMode=cv2.BORDER_REPLICATE)
        n = semelhanca(ref, tenta)
        if n > nota:
            melhor, nota = tenta, n
    except cv2.error:
        pass
    if min(h, w) < 32:
        return melhor, nota
    a8 = cv2.GaussianBlur(cinza(ref), (0, 0), 2).astype(np.uint8)
    dis = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    # Superfícies planas afinam em passos: largo primeiro, depois perto da linha.
    for raio in ((suave, suave * 0.5) if plano and min(h, w) > 500 else (suave,)):
        b8 = cv2.GaussianBlur(cinza(melhor), (0, 0), 2).astype(np.uint8)
        fluxo = np.clip(dis.calc(a8, b8, None), -limite, limite)
        if plano:
            forca = np.minimum(contraste(ref), contraste(melhor)) ** 2
            forca[forca < 500] = 0
            base = cv2.GaussianBlur(forca, (0, 0), raio) + 4
            fluxo = np.dstack([cv2.GaussianBlur(fluxo[..., i].astype(np.float32) * forca, (0, 0), raio) / base for i in (0, 1)])
        else:
            fluxo = np.dstack([cv2.GaussianBlur(cv2.medianBlur(fluxo[..., i].astype(np.float32), 5), (0, 0), raio) for i in (0, 1)])
        tenta = cv2.remap(melhor, xx + fluxo[..., 0], yy + fluxo[..., 1], cv2.INTER_LANCZOS4, borderMode=cv2.BORDER_REPLICATE)
        n = semelhanca(ref, tenta)
        if n <= nota:
            break
        melhor, nota = tenta, n
    return melhor, nota


def ajusta_cor(ref, gerada, sigma, forca=0.85, peso=None):
    """Aproxima as massas de cor do original sem tocar no detalhe novo.

    `peso` (0..1) limita a média aos pixels do objeto, para o fundo da folha
    não manchar a borda.
    """
    r, g = ref.astype(np.float32), gerada.astype(np.float32)
    if peso is None:
        dif = cv2.GaussianBlur(r, (0, 0), sigma) - cv2.GaussianBlur(g, (0, 0), sigma)
    else:
        p = peso.astype(np.float32)[..., None]
        base = cv2.GaussianBlur(p[..., 0], (0, 0), sigma)[..., None] + 1e-3
        dif = (cv2.GaussianBlur(r * p, (0, 0), sigma) - cv2.GaussianBlur(g * p, (0, 0), sigma)) / base
    return np.clip(g + dif * forca, 0, 255).astype(np.uint8)


def amplia_alfa(alfa, w, h):
    """Contorno liso para máscara de um bit; interpolação para alfa suave."""
    if alfa.min() == 255:
        return np.full((h, w), 255, np.uint8)
    meio = np.count_nonzero((alfa > 8) & (alfa < 247))
    borda = max(1, np.count_nonzero(cv2.morphologyEx((alfa > 127).astype(np.uint8), cv2.MORPH_GRADIENT, np.ones((3, 3), np.uint8))))
    grande = cv2.resize(alfa.astype(np.float32), (w, h), interpolation=cv2.INTER_CUBIC)
    if meio > borda * 0.35:
        return np.clip(grande, 0, 255).astype(np.uint8)
    escala = w / alfa.shape[1]
    grande = cv2.GaussianBlur(grande, (0, 0), 0.75 * escala)
    return np.clip((grande - 127.5) * escala * 1.3 + 127.5, 0, 255).astype(np.uint8)


def espalha(cor, valido):
    """Leva a cor interna mais próxima para a borda, sem vazar o fundo da folha."""
    if valido.all() or not valido.any():
        return cor
    _, rotulo = cv2.distanceTransformWithLabels((~valido).astype(np.uint8), cv2.DIST_L2, 5, labelType=cv2.DIST_LABEL_PIXEL)
    tabela = np.zeros((rotulo.max() + 1, 3), cor.dtype)
    tabela[rotulo[valido]] = cor[valido]
    return np.where(valido[..., None], cor, tabela[rotulo])


def sem_vazio(cor, alfa, margem, vazio=(128, 128, 128), solta=False):
    """Cor válida para a borda: tira do contorno o cinza da folha que sobrou.

    Só examina a faixa de `margem` pixels junto do vazio; dentro do objeto, um
    cinza é cor de verdade. `solta`: a beira do recorte também toca a folha.
    """
    dentro = (alfa > 0.5).astype(np.uint8)
    longe = cv2.distanceTransform(cv2.copyMakeBorder(dentro, 1, 1, 1, 1, cv2.BORDER_REPLICATE), cv2.DIST_L2, 5)[1:-1, 1:-1]
    limite = 22 if solta else 34
    perto = np.abs(cor.astype(np.int16) - np.array(vazio, np.int16)).max(axis=2) < limite
    n = 3 if solta else 5
    perto = cv2.dilate((perto & (longe < margem)).astype(np.uint8), np.ones((n, n), np.uint8)) > 0
    bom = (longe > 1.5) & ~(perto & (longe < margem + 2))
    if solta:
        bom[:2], bom[-2:], bom[:, :2], bom[:, -2:] = False, False, False, False
    return bom
