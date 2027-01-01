"""Movimento dos avatares: mede, no original, como cada peça se mexe.

A peça HD é um desenho único. Este script compara cada quadro nativo com o
quadro que serviu de referência e guarda a transformação afim correspondente.
O jogo aplica essa transformação à peça HD: o balanço é o do original, sem
gerar desenho novo. Em ORBITAS, a peça tem corpos soltos e cada um segue o
seu próprio caminho. Saída: assets/hd/avatars/xfs/motion.json
"""
import json
from multiprocessing import Pool
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

RAIZ = Path(__file__).resolve().parents[4]
Z, LADO, ORIGEM = 4, 200, (110, 130)
# Peças com dois corpos que giram em volta da cabeça (Orbiting Moon).
ORBITAS = ("xfs:0:2:19|layer:0", "xfs:1:2:19|layer:0")
_folhas = {}


def folha(caminho):
    if caminho not in _folhas:
        _folhas[caminho] = np.asarray(Image.open(RAIZ / caminho.replace("res://", "")).convert("RGBA")).astype(np.float32)
    return _folhas[caminho]


def quadro(camada, i):
    """Quadro em tela fixa, com cor já multiplicada pelo alfa."""
    f = camada["frames"][i]
    x, y, w, h = map(int, f["region"])
    X, Y = int(f["offset"][0]) + ORIGEM[0], int(f["offset"][1]) + ORIGEM[1]
    tela = np.zeros((LADO, LADO, 4), np.float32)
    peca = folha(camada["atlas"])[y:y + h, x:x + w].copy()
    peca[..., :3] *= peca[..., 3:] / 255
    a, b = max(0, -Y), max(0, -X)
    peca = peca[a:LADO - Y, b:LADO - X]
    tela[Y + a:Y + a + peca.shape[0], X + b:X + b + peca.shape[1]] = peca
    return tela


def erro(ref, movido, m):
    saida = cv2.warpAffine(movido, m, (LADO, LADO), flags=cv2.INTER_LINEAR | cv2.WARP_INVERSE_MAP)
    return float(np.abs(cv2.GaussianBlur(saida, (0, 0), 0.7) - cv2.GaussianBlur(ref, (0, 0), 0.7)).sum())


def mede(ref, alvo):
    """Transformação ponto-da-referência -> ponto-do-quadro."""
    nada = np.array([[1, 0, 0], [0, 1, 0]], np.float32)
    # `alvo` como modelo: ECC devolve alvo -> referência.
    parado = erro(alvo, ref, nada)
    if parado < 1:
        return nada, 0.0, 0.0
    cinza = lambda t: cv2.GaussianBlur(cv2.resize(t[..., :3].mean(2) * 0.6 + t[..., 3] * 0.6, None, fx=Z, fy=Z, interpolation=cv2.INTER_CUBIC), (0, 0), 3)
    a, b = cinza(alvo), cinza(ref)
    ys, xs = np.nonzero(np.maximum(a, b) > 8)
    if len(ys) == 0:
        return nada, parado, parado
    s = np.s_[max(0, ys.min() - 16):ys.max() + 17, max(0, xs.min() - 16):xs.max() + 17]
    ox, oy = s[1].start / Z, s[0].start / Z
    a, b = a[s], b[s]
    melhor, menor, partida = nada, parado * 0.97, np.eye(2, 3, dtype=np.float32)
    for modelo in (cv2.MOTION_TRANSLATION, cv2.MOTION_EUCLIDEAN, cv2.MOTION_AFFINE):
        try:
            _, w = cv2.findTransformECC(a, b, partida.copy(), modelo, (3, 80, 1e-5), None, 1)
        except cv2.error:
            continue
        m = w.copy()
        m[:, 2] = (m[:, 2] + (Z - 1) / 2 * (m[:, 0] + m[:, 1] - 1)) / Z  # centro do pixel
        m[:, 2] += np.array([ox, oy]) - m[:, :2] @ np.array([ox, oy])
        if np.abs(m[:, :2] - np.eye(2)).max() > 0.35:
            continue
        e = erro(alvo, ref, m)
        # Só aceita um modelo mais solto quando ele explica bem mais.
        if e < menor * (1 if modelo == cv2.MOTION_TRANSLATION else 0.93):
            melhor, menor = m, e
            partida = w
    ida = cv2.invertAffineTransform(melhor)
    return ida, parado, erro(alvo, ref, melhor)


def peca(args):
    chave, camada, fonte, janela = args
    n = len(camada["frames"])
    metade = n // 2 if n in (22, 44) else n
    ini = fonte // metade * metade
    ref = quadro(camada, fonte)
    saida, antes, depois = [], 0, 0
    for i in range(metade):
        m, p, d = mede(ref, quadro(camada, ini + i))
        antes += p
        depois += d
        # Para a janela em que o jogo desenha a peça HD.
        o = np.array(ORIGEM, np.float32) + camada["frames"][fonte]["offset"] - np.array(janela[:2])
        t = m[:, 2] + m[:, :2] @ o - o
        saida.append([round(float(v), 4) for v in (m[0, 0], m[1, 0], m[0, 1], m[1, 1], t[0], t[1])])
    return chave, saida, antes, depois


def corpos(imagem):
    """Os dois corpos opacos da imagem, do mais escuro ao mais claro: caixa e centro."""
    solido = (imagem[..., 3] > 127).astype(np.uint8)
    _, rotulos, medidas, centros = cv2.connectedComponentsWithStats(solido)
    maiores = sorted(range(1, len(medidas)), key=lambda n: -medidas[n][cv2.CC_STAT_AREA])[:2]
    assert len(maiores) == 2, "a peça não tem dois corpos separados"
    maiores.sort(key=lambda n: imagem[..., :3][rotulos == n].mean())
    return [([int(v) for v in medidas[n][:4]], centros[n] + 0.5) for n in maiores]


def orbita(camada, fonte, entrada, caminho):
    """Recorte de cada corpo na folha HD e o centro dele em cada quadro nativo."""
    x, y, w, h = entrada["region"]
    recortes = [[x + c[0], y + c[1], c[2], c[3]] for c, _ in corpos(folha(caminho)[y:y + h, x:x + w])]
    metade = len(camada["frames"]) // 2
    ini = fonte // metade * metade
    # A janela do jogo e o recorte do quadro diferem por um deslocamento fixo.
    base = np.array(entrada["native_rect"][:2]) - camada["frames"][fonte]["offset"]
    trilhas = [[], []]
    for i in range(ini, ini + metade):
        f = camada["frames"][i]
        a, b, c, d = map(int, f["region"])
        for trilha, (_, centro) in zip(trilhas, corpos(folha(camada["atlas"])[b:b + d, a:a + c])):
            trilha.append([1, 0, 0, 1, *(round(float(v), 4) for v in base + f["offset"] + centro)])
    return recortes, trilhas


def principal():
    itens = {r["key"]: r for r in json.loads((RAIZ / "assets/xfs/avatars/catalog.json").read_text())["records"]}
    catalogo = json.loads((RAIZ / "assets/hd/avatars/xfs/catalog.json").read_text())
    pecas = catalogo["layers"]
    lote = [(k, itens[v["key"]]["layers"][v["layer"]], v["source_frame"], v["native_rect"]) for k, v in pecas.items() if v["key"] in itens and k not in ORBITAS]
    with Pool(8) as pool:
        feitos = pool.map(peca, lote, chunksize=8)
    a, d = sum(f[2] for f in feitos), sum(f[3] for f in feitos)
    print("peças", len(feitos), "diferença explicada", round(1 - d / a, 3))
    piores = sorted(feitos, key=lambda f: -(f[3] / (f[2] + 1)))[:12]
    print([(f[0], round(f[3] / (f[2] + 1), 2)) for f in piores])
    parado = [1, 0, 0, 1, 0, 0]
    dados = {k: s for k, s, _, _ in feitos if any(q != parado for q in s)}
    recortes = {}
    for k in ORBITAS:
        v = pecas[k]
        recortes[k], trilhas = orbita(itens[v["key"]]["layers"][v["layer"]], v["source_frame"], v, catalogo["sheets"][v["sheet"]]["file"])
        dados.update({f"{k}|orbit:{n}": t for n, t in enumerate(trilhas)})
    (RAIZ / "assets/hd/avatars/xfs/motion.json").write_text(
        '{"version":1,"orbits":' + json.dumps(recortes, separators=(",", ":")) + ',"frames":{\n' + ",\n".join(f'{json.dumps(k)}:{json.dumps(v, separators=(",", ":"))}' for k, v in sorted(dados.items())) + "\n}}\n")
    print("com movimento", len(dados))


if __name__ == "__main__":
    principal()
