"""Folhas de interface e efeitos: junta quadros originais, refaz e recoloca.

  folhas.py refs   [grupo ...]  folhas ampliadas + prompts + fila
  folhas.py montar [grupo ...]  registra, recorta e grava a arte nova e o catálogo

Cada quadro volta exatamente à sua posição na imagem original, 3× mais denso.
Quadros idênticos são refeitos uma vez só. O alfa é sempre o do original.
"""
import hashlib
import json
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
from mapas import ARTE, RAIZ, gerada as folha_gerada, mundos
from registro import ajusta_cor, amplia_alfa, espalha, liso_do_original, registra, sem_vazio

ESCALA = 3
SAIDA = "assets/hd/beta/art"
CATALOGO = RAIZ / "assets/hd/beta/art.json"
PAISAGEM = (1536, 1024)
QUADRADO = (1254, 1254)
JOGO = "GunBound-style cartoon artillery game"
TINTA = ("Repaint this sprite sheet of a {jogo} user interface as a high-definition modern version: {tema}. "
         "Strict in-place upgrade: every cell, shape, outline, icon and letter stays at exactly the same position and size, "
         "because each cell is cut out again by the original outline. Same colors, same layout, same lettering and spelling. "
         "Crisp smooth vector-clean edges, rich glossy cartoon shading, legible sharp lettering, no pixelation, no blur, no noise. "
         "It must read as the very same picture, only cleaner and sharper: plain flat surfaces stay plain and flat, thin lines stay thin, "
         "letter fill colors stay as they are. Do not add screws, rivets, frames, bevels, borders or ornaments that are not in the image. "
         "Do not add, remove, merge or move anything. Keep the empty area flat gray (#808080) with no shadow or glow on it.")
LUZ = ("Repaint this sprite sheet of light effects from a {jogo} as a high-definition modern version: {tema}. "
       "Strict in-place upgrade: every frame keeps exactly the same position, size, shape and brightness, because it replaces "
       "the original frame of an animation. Same colors. Smooth luminous gradients and sharp fine detail, no pixelation, no noise. "
       "Do not add, remove or move anything. Keep the empty area pure black (#000000).")


def le_json(caminho):
    return json.loads((RAIZ / caminho).read_text())


def tira(caminho, cw, ch, quadros=None, passo=None):
    """Quadros em linha (ou grade) de uma imagem."""
    with Image.open(RAIZ / caminho) as im:
        w, h = im.size
    colunas = max(1, round(w / (passo or cw)))
    total = quadros or colunas * max(1, h // ch)
    return [(caminho, (i % colunas * (passo or cw), i // colunas * ch, min(w, i % colunas * (passo or cw) + cw), min(h, i // colunas * ch + ch))) for i in range(total)]


def inteira(caminho):
    with Image.open(RAIZ / caminho) as im:
        return [(caminho, (0, 0) + im.size)]


def janelas(caminho, jw, jh, sobra=0.1):
    """Imagem grande em janelas sobrepostas, costuradas depois."""
    with Image.open(RAIZ / caminho) as im:
        w, h = im.size

    def pontos(total, lado):
        if lado >= total:
            return [(0, total)]
        n = 1 + int(-(-(total - lado) // (lado * (1 - sobra))))
        return [(round(i * (total - lado) / (n - 1)), lado) for i in range(n)]
    return [(caminho, (x, y, x + a, y + b), "janela") for y, b in pontos(h, jh) for x, a in pontos(w, jw)]


def chrome(*chaves):
    manifesto = le_json("assets/classic/manifest.json")["strips"]
    return [c for k in chaves for c in tira("assets/classic/" + manifesto[k]["file"], *manifesto[k]["frame_size"], manifesto[k]["frames"])]


def sala(catalogo, filtro=lambda k: True):
    saida = []
    for chave, r in le_json(f"assets/classic/room/{catalogo}/catalog.json")["assets"].items():
        if filtro(chave):
            saida += tira("assets/classic/" + r["file"], *map(int, r["frame_size"]), int(r.get("frames", 1)))
    return saida


def quadros_xfs(pasta, *entradas):
    catalogo = le_json(f"assets/xfs/{pasta}/catalog.json")["frames"]
    saida = []
    for chave, r in catalogo.items():
        if chave.split(":")[0] in entradas:
            saida += inteira(r["file"].replace("res://", ""))
    return saida


def jewel(*folhas):
    j = le_json("assets/xfs/jewel/catalog.json")
    return [c for f in folhas for c in tira(f"assets/xfs/jewel/{f}.png", *map(int, j["sheets"][f]["cell"]), int(j["sheets"][f]["frames"]))]


H, O, I = "assets/xfs/hud/", "assets/openbound/hud/", "assets/xfs/items/"
OI, W, OW = "assets/openbound/items/", "assets/xfs/weather/", "assets/openbound/weather/"
UM = ["Blood", "BungeShot", "ChangeWind", "EnergyUp1", "PowerUp"]
DOIS = ["Dual", "DualPlus", "EnergyUp2", "TeamTeleport", "Teleport", "Thunder"]
MOBILES = ["mobile%02d" % i for i in range(1, 15)] + ["mobile_knight", "mobile_aduka", "mobile_dragon"]
PIXEL = ["FontBlueTurnCounter:13x17", "FontCrosshairAngle:10x12", "FontCurrentAngle:15x15", "FontDamage:14x19", "FontDelay:8x9",
         "FontGold:15x15", "FontPreviousAngle:10x8", "FontRedTurnCounter:13x17", "FontTurnTimer:66x82", "FontWindCompass:13x19",
         "NativeAngleDigits:8x10", "NativeAngleMinus:5x2", "NativeGoldDigits:19x24", "NativeTimerDigits:28x45", "NativeTimerDot:6x6",
         "NativeTimerFraction:17x28", "NativeWindDigits:10x17", "NativeWindLabel:19x5", "MovementMetter:400x9", "NativeMoveFill:400x12",
         "NativeMovement:400x8", "NativeStrength:400x22", "StrenghtMetter:400x19", "CrosshairPointer:5x27", "CrosshairFrame:83x83"]


def grupos():
    """nome: (modo, ampliação na folha, formato, tema, quadros)."""
    g = {}
    hud = le_json("assets/xfs/hud/catalog.json")["files"]
    g["lobby_fundo"] = ("tinta", 3.2, PAISAGEM, "one tile of the lobby screen: glossy blue metal frames over a snowy mountain village", janelas("assets/classic/lobby/back.png", 480, 320))
    g["lobby_paineis"] = ("tinta", 2.7, PAISAGEM, "the CHATTING and CHANNEL panels, glossy teal header bars, dark teal wells and scroll rails",
                          inteira("assets/classic/lobby/chat.png") + inteira("assets/classic/lobby/channel.png") + inteira("assets/classic/lobby/buddy_fill.png"))
    rodape = [k for k in le_json("assets/classic/manifest.json")["strips"]]
    g["botoes_grandes"] = ("tinta", 3.3, PAISAGEM, "glossy steel-blue menu buttons in rows of four states (normal, lit, pressed, gray disabled) with icon and lettering EXIT, RANKING, AVATAR, CREATE, JOIN, CHANGE TEAM, START",
                           chrome(*[k for k in rodape if k.startswith("b_gamelist_") and k.split("_")[-1] in ("exit", "ranking", "avatar", "create", "join")], "b_ready_exit", "b_ready_changeteam", "b_ready_startgame", "b_ready_start")
                           + sala("settings", lambda k: k == "room_footer_shell"))
    g["botoes_medios"] = ("tinta", 3.6, PAISAGEM, "small glossy pill buttons in several states (normal, lit, pressed, gray disabled, golden active) with lettering View All, Waiting, Friends, Go To, SOLO, arrows, OK, CANCEL, SETTINGS",
                          chrome("b_gamelist_viewall", "b_gamelist_wait", "b_gamelist_friend", "b_gamelist_directgo", "b_gamelist_prev", "b_gamelist_next", "b_ready_solo", "b_ready_mapprev", "b_ready_mapnext")
                          + sala("settings", lambda k: k in ("room_settings_ok", "room_settings_cancel", "room_settings_word")))
    g["canais"] = ("tinta", 6, PAISAGEM, "small round numbered channel badges 1 to 8, states golden, gray and blue", chrome(*["b_gamechat_ch%d" % i for i in range(1, 9)]))
    g["sala_fundo"] = ("tinta", 3.2, PAISAGEM, "one tile of the battle room screen: glossy cyan header, flat blue player slots, orange map panel, dark teal wells, glossy blue metal frames", janelas("assets/classic/room/back.png", 480, 320))
    g["sala_mobiles"] = ("tinta", 4.5, PAISAGEM, "vehicle selection icons, each cute cartoon war machine drawn on a glossy rounded square tile, five states per row",
                         chrome(*["b_ready_" + m for m in MOBILES]) + sala("reference", lambda k: k == "room_random"))
    g["sala_mapas"] = ("tinta", 3.6, PAISAGEM, "thumbnails of game maps, colorful cartoon landscapes; a few have a big question mark", sala("details", lambda k: k == "room_maps"))
    g["sala_retratos"] = ("tinta", 3.2, PAISAGEM, "character cards: a cute cartoon war machine with its name on top (such as ARMOR MOBILE, BIG FOOT, ICE) and its class at the bottom", sala("details", lambda k: k == "room_portraits"))
    g["sala_itens"] = ("tinta", 5, PAISAGEM, "battle item icons for an inventory: bomb devil, bandage, medical syringe, shovel, propeller, crystal, thunder cloud, teleport; colored and gray versions with small price dots and numbers", sala("polish"))
    g["sala_estado"] = ("tinta", 4.4, PAISAGEM, "glossy light-blue pill labels with lettering (SOLO, 1:1, 2:2, 3:3, 4:4, A SIDE, B SIDE, NODEATH, BASIC and others), green READY tags, a golden key, orange letter A and B team plates with hazard stripes, scroll arrows",
                        sala("status", lambda k: k != "room_size") + sala("reference", lambda k: k != "room_random") + inteira("assets/xfs/maps/ui/bside.png") + jewel("room_jewel"))
    g["sala_tamanho"] = ("tinta", 4.6, PAISAGEM, "four glossy pill labels with outlined lettering that reads 1 : 1 . The middle mark is a COLON made of two separate small white dots, one above the other, each with its own dark outline and a clear gap between them; it is never the digit 8",
                         sala("status", lambda k: k == "room_size"))
    g["sala_janela"] = ("tinta", 4, PAISAGEM, "an empty dialog window frame, glossy blue metal", sala("settings", lambda k: k == "room_settings_frame"))
    g["carregando"] = ("tinta", 3.2, PAISAGEM, "one tile of a loading panel: glossy blue metal frame, dark wells, red progress bar", janelas("assets/classic/loading/load_back.png", 440, 244) + inteira("assets/classic/loading/load_bar.png"))
    previas = sorted({m["preview"].replace("res://", "") for m in le_json("assets/xfs/maps/catalog.json")["maps"]}) + ["assets/classic/loading/miramo_town.png"]
    g["previas"] = ("tinta", 2.92, QUADRADO, "top: left half, bottom: right half of a wide map preview painting; the map name is written in small white italic letters in the top left corner of the first half",
                    [c for p in previas for c in janelas(p, 408, 209, 0.12)])
    g["patentes"] = ("tinta", 9, PAISAGEM, "tiny military rank badges: axes, wands, dragons, stones, chick, GM", tira("assets/classic/ranks/rank1.png", 15, 25) + tira("assets/classic/ranks/rank2.png", 25, 15))
    g["hud_barras"] = ("tinta", 3.4, PAISAGEM, "pieces of the battle HUD bars: glossy blue metal, numbered keys 1, 2, SS, ESC, F1, F6, F7, F8, white weather tray, black power gauge, yellow and black hazard stripes",
                       [c for f in ("NativeHeader", "NativeFooter") for c in janelas(H + f + ".png", 430, 60)] + inteira(H + "NativeMoveExpanded.png")[:0]
                       + [c for f in ("NativeMoveExpanded", "NativeMoveFrame") for c in janelas(H + f + ".png", 430, 60)])
    g["hud_paineis"] = ("tinta", 4.4, PAISAGEM, "small battle HUD panels: purple gold counter, A score and B score LED panels with hazard stripes, life panel, DRAG and SLICE plates, power needle, selector",
                        [c for f in ("NativeGoldPanel", "NativeJewelPanel", "NativeJewelPanelB", "NativeLifePanel", "NativeDrag", "NativeSlice", "NativeSelector", "NativePreviousPower", "ShotStrenghtSelector", "PreviousShootingStrenghtPointer") for c in inteira(H + f + ".png")])
    g["hud_botoes"] = ("tinta", 5.4, PAISAGEM, "square battle HUD keys in states blue, light blue, pressed, gray and lit green LED, lettering 1, 2, SS, ESC with wrench, F8 with arrow; round blue close buttons with X; radio dot",
                       [c for n in (1, 2, 3) for c in tira(H + f"NativeShot{n}.png", 35, 34)] + tira(H + "NativeOptions.png", 40, 30) + tira(H + "NativeSkip.png", 40, 30)
                       + tira(H + "ShotSelector.png", 37, 37) + tira(H + "Options.png", 23, 23, 4, 60) + tira(H + "SkipTurn.png", 23, 23, 4, 60) + tira(H + "NativeOptionClose.png", 25, 23) + inteira(H + "NativeOptionRadio.png") + tira(H + "PopupAccept.png", 20, 25))
    g["hud_opcoes"] = ("tinta", 2.5, PAISAGEM, "the battle Configuration window: teal title bar, dark teal well, blue metal frame, lettering Shooting mode, DRAGSHOT, SLICE, SNIPER, Mouse scroll speed, SLOW, FAST, Sound, MIDI, MP3, MUSIC, EFFECT, OFF, MAX, 3d effect, HIGH, NORMAL, LOW, Background, ON, OFF; and OK and QUIT buttons in four states",
                       inteira(H + "NativeOptionsPanel.png") + tira(H + "NativeOptionOK.png", 82, 33) + tira(H + "NativeOptionQuit.png", 83, 34))
    g["hud_clima"] = ("tinta", 5.4, PAISAGEM, "round weather icons: red comet, swirl tornado, electric snow circle, sun, dark devil, moon, black eclipse, water drop, mirror, question mark, letters; the second set is gray",
                      tira(H + "NativeWeather.png", 31, 27) + tira(H + "WeatherIcons.png", 22, 22) + tira(OW + "WeatherIcons.png", 22, 22))
    g["hud_bussola"] = ("tinta", 5.2, PAISAGEM, "wind compass parts: steel dial, glass ring, white, yellow and red arrows; numbered countdown balloons 20 to 0 in blue, orange and red; orange square frame; thin health bar frame",
                        [c for f in ("CompassBackground", "CompassForeground", "CompassWhiteArrow", "CompassYellowArrow", "CompassRedArrow", "WeatherFrame") for c in inteira(O + f + ".png")] + tira(O + "TurnCounterBalloon.png", 34, 31))
    g["itens_batalha"] = ("tinta", 5, PAISAGEM, "battle item buttons in four states (normal, lit, pressed, dim): bomb devil, propeller, bandage, medical syringe, shovel, thunder cloud, teleport, armored devil; colored frames",
                          [c for d in (I,) for n in UM for c in tira(d + f"Item{n}.png", 37, 36)] + [c for d in (I,) for n in DOIS for c in tira(d + f"Item{n}.png", 73, 36)])
    g["itens_batalha_ob"] = ("tinta", 5, PAISAGEM, "battle item buttons in four states (normal, lit, pressed, dim): bomb devil, propeller, bandage, medical syringe, shovel, thunder cloud, teleport, armored devil; colored frames",
                             [c for n in UM for c in tira(OI + f"Item{n}.png", 37, 36)] + [c for n in DOIS for c in tira(OI + f"Item{n}.png", 73, 36)])
    g["itens_janela"] = ("tinta", 2.5, PAISAGEM, "the SELECT ITEM window",
                         inteira(OI + "SelectItemBackground.png"))
    g["loja_fundo"] = ("tinta", 3.2, PAISAGEM, "one tile of the avatar shop screen: AVATAR SHOP, MY AVATAR and EXITEM lettering, glossy blue metal frames, dark teal wells, list stripes", janelas("assets/xfs/shop/store_back/000.png", 480, 320))
    g["loja_paineis"] = ("tinta", 3.1, PAISAGEM, "avatar shop cards with blue awning and white portrait window, tags BOY, GIRL, sale and status tags, list stripe, side panel MY AVATAR", quadros_xfs("shop", "store_avatar", "store_myavatar"))
    g["loja_janelas"] = ("tinta", 2.4, PAISAGEM, "avatar shop dialog windows with lettering BUY ITEM, SELL ITEM and others, glossy blue frames", quadros_xfs("shop", "store_window_back"))
    entradas = [k for k in le_json("assets/xfs/shop/catalog.json")["entries"] if k.startswith("b_")]
    g["loja_botoes"] = ("tinta", 3.9, PAISAGEM, "avatar shop buttons in states normal, lit, pressed, gray disabled and golden active: category icons, Try, Buy, Sell, Laundry, Gift, EXIT, BUDDY, CASH CHARGE, Buy for gold, Buy for cash, CANCEL, arrows", quadros_xfs("shop", *entradas))
    faltam = [r["portrait"].replace("res://", "") for r in json.loads((RAIZ / "assets/xfs/avatars/catalog.json").read_text())["records"]
              if r["key"] not in json.loads((RAIZ / "assets/hd/avatars/xfs/catalog.json").read_text())["portraits"]]
    legado = [r["portrait"].replace("res://", "") for r in json.loads((RAIZ / "assets/openbound/avatars/catalog.json").read_text())]
    g["retratos"] = ("recorte", 5, PAISAGEM, "small thumbnails of avatar pieces for a shop: heads with hats and hair, clothes, goggles, flags, each a cartoon drawing with clean dark outline", sum((inteira(c) for c in faltam + legado if (RAIZ / c).exists()), []))
    g["loja_icones"] = ("tinta", 8, PAISAGEM, "tiny avatar attribute icons: fist, heart, shield, clock, shovel, star and similar", quadros_xfs("shop", "store_icon"))
    g["resultado"] = ("tinta", 2.3, PAISAGEM, "match result panels: golden trophies with WIN, white flags with LOSE, teal header, dark teal wells with faint doodles, blue and yellow player rows with hazard stripes and big letters A and B, OK buttons", quadros_xfs("result", "result_back", "b_result_confirm"))
    g["random"] = ("tinta", 6, PAISAGEM, "a small orange cartoon robot bird, idle animation frames", tira("assets/openbound/random/CharacterSpritesheet.png", 28, 47))
    g["jewel_corpos"] = ("tinta", 5.6, PAISAGEM, "small cartoon robot targets with a round number badge above, colors red 25, yellow 10, blue 5 and black -5, animation frames", jewel("jewel1", "jewel2", "jewel3", "jewel4"))
    g["thor"] = ("tinta", 2.4, PAISAGEM, "the Thor satellite weapon: round blue and violet mechanical core with red segments, steel cannons on the left and folding arms, animation frames", tira("assets/xfs/thor/ThorBody.png", 157, 150))
    g["clima_tornado"] = ("tinta", 4, PAISAGEM, "vertical column of a blue cartoon tornado wrapped in wind bands with dark outlines", tira(W + "TornadoTexture.png", 128, 256))
    g["clima_random"] = ("tinta", 4, PAISAGEM, "vertical wooden column with weather icons", tira(OW + "Random.png", 128, 256))
    g["clima_raios"] = ("luz", 4, PAISAGEM, "vertical lightning bolts, white core with blue glow", tira(W + "LightningTexture.png", 128, 256))
    g["clima_raio_fino"] = ("luz", 4, PAISAGEM, "thin vertical lightning bolts, white core", tira(W + "Lightning.png", 64, 256))
    g["clima_fogo"] = ("luz", 4, PAISAGEM, "vertical columns of light: golden force wall, mirror column, dark weakness column", tira(W + "FirewallTexture.png", 128, 256) + tira(OW + "Mirror.png", 128, 256))
    g["clima_agua"] = ("luz", 4, PAISAGEM, "vertical streaks of falling water and thin laser beams", inteira("assets/classic/combat/WaterEffect.png"))
    g["clima_laser"] = ("luz", 4, PAISAGEM, "thin vertical laser beams of white light", inteira("assets/xfs/thor/LaserEffect.png"))
    g["faiscas"] = ("luz", 5, PAISAGEM, "small particle frames: glowing orbs, smoke puffs, sparks, fire bursts and green bubbles fading out", tira(W + "CrashTexture.png", 32, 32))
    g["teleporte"] = ("luz", 2.6, PAISAGEM, "teleport explosion animation: glowing core, ring wave and golden sparks fading out", tira(I + "Teleport1.png", 190, 192, 19))
    g["teleporte_tiro"] = ("luz", 8, PAISAGEM, "teal energy bolt animation", tira(I + "TeleportBullet.png", 43, 39))
    g["usando_item"] = ("luz", 2.9, PAISAGEM, "green healing bubbles rising with small light trails, animation frames", tira(OI + "UsingItemBigfoot.png", 129, 130, 20) + tira(OI + "UsingItemMage.png", 109, 150, 20))
    g["thor_luz"] = ("luz", 6, PAISAGEM, "small red electric sparks", tira("assets/xfs/thor/ThorLight.png", 175, 126, 56))
    g["jewel_luz"] = ("luz", 5.6, PAISAGEM, "small blue electric sparks shrinking away", jewel("jewel1l", "jewel2l", "jewel3l", "jewel4l"))
    g["jewel_pontos"] = ("luz", 2.9, PAISAGEM, "score numbers 25, 10, 5 and -5 glowing, growing and fading out", jewel("jflame1", "jflame2", "jflame3", "jflame4"))
    for nome, mapa in mundos().items():
        g["particula_" + nome] = ("tinta", 5.2, PAISAGEM, "small pieces of debris from a cartoon terrain, tumbling animation frames", tira(mapa["particle"].replace("res://", ""), 48, 48, mapa["particle_frames"]))
    pixel = []
    for item in PIXEL:
        nome, tam = item.split(":")
        cw, ch = map(int, tam.split("x"))
        for base in (H, O):
            if (RAIZ / base / (nome + ".png")).exists():
                with Image.open(RAIZ / base / (nome + ".png")) as im:
                    pixel += tira(base + nome + ".png", min(cw, im.width), min(ch, im.height))
    miras = sorted((RAIZ / O).glob("Crosshair*S[12S]*.png"))
    pixel += [c for p in miras for c in inteira(str(p.relative_to(RAIZ)))]
    pixel += [c for f in ("SelectedPlayerTurnBG", "HealthBarFrame") for c in inteira(O + f + ".png")]
    pixel += tira(OI + "TabIndex.png", 82, 30) + tira(OI + "MatchStatus.png", 217, 35) + inteira(I + "MatchStatus.png")
    pixel += quadros_xfs("shop", "numfont") + quadros_xfs("result", "numfont") + jewel("score_digits") + inteira(H + "NativeWindTexture.png") + tira(OW + "Weakness.png", 128, 256)
    g["liso"] = ("liso", 1, PAISAGEM, "", pixel)
    return g


# ---------------------------------------------------------------- folhas

_abertas = {}


def tapa_furos(rgba):
    """No cliente o preto puro virou transparência: por dentro do ícone, é preto."""
    vazio = rgba[..., 3] == 0
    _, rotulos = cv2.connectedComponents(np.pad(vazio.astype(np.uint8), 1, constant_values=1), connectivity=4)
    furo = vazio & (rotulos != rotulos[0, 0])[1:-1, 1:-1]
    saida = rgba.copy()
    saida[furo] = (0, 0, 0, 255)
    return saida


def abre(caminho):
    if caminho not in _abertas:
        imagem = Image.open(RAIZ / caminho).convert("RGBA")
        # Ícones de item, MatchStatus e o eclipse; nas letras soltas, o furo é desenho.
        _abertas[caminho] = Image.fromarray(tapa_furos(np.asarray(imagem))) if "/items/Item" in caminho or caminho in ("assets/xfs/hud/WeatherIcons.png", "assets/xfs/items/MatchStatus.png") else imagem
    return _abertas[caminho]


def pecas(quadros, modo="tinta"):
    """Junta os quadros idênticos; cada peça guarda todos os seus destinos."""
    vistas = {}
    for q in quadros:
        a = np.asarray(abre(q[0]).crop(q[1]))
        visivel = a[..., 3] > 0
        if modo == "luz":
            visivel = (a[..., :3].max(axis=2) * (a[..., 3] / 255.0)) > 5
        if not visivel.any():
            continue
        if len(q) == 2 and not visivel.all():
            ys, xs = np.where(visivel.any(axis=1))[0], np.where(visivel.any(axis=0))[0]
            x0, y0 = max(0, xs[0] - 2), max(0, ys[0] - 2)
            x1, y1 = min(a.shape[1], xs[-1] + 3), min(a.shape[0], ys[-1] + 3)
            a = a[y0:y1, x0:x1]
            q = (q[0], (q[1][0] + int(x0), q[1][1] + int(y0), q[1][0] + int(x1), q[1][1] + int(y1)))
        corte = Image.fromarray(a)
        chave = hashlib.sha1(a.tobytes() + str(a.shape).encode()).hexdigest()
        vistas.setdefault(chave, {"img": corte, "destinos": []})["destinos"].append([q[0], list(q[1]), len(q) > 2])
    return list(vistas.values())


def arruma(lista, zoom, formato):
    """Prateleiras na ordem dada, para os estados ficarem lado a lado."""
    folhas, x, y, alto, vao = [[]], 12, 12, 0, 14
    for p in lista:
        z = min(zoom, (formato[0] - 24) / p["img"].width, (formato[1] - 24) / p["img"].height)
        w, h = round(p["img"].width * z), round(p["img"].height * z)
        if x + w > formato[0] - 8 and x > 12:
            x, y, alto = 12, y + alto + vao, 0
        if y + h > formato[1] - 8 and folhas[-1]:
            folhas.append([])
            x, y, alto = 12, 12, 0
        folhas[-1].append((p, (x, y, w, h)))
        x, alto = x + w + vao, max(alto, h)
    return folhas


def na_folha(img, modo, w, h):
    a = np.asarray(img).astype(np.float32)
    if modo == "luz":
        cor = a[..., :3] * a[..., 3:] / 255
    else:
        cor = np.where(a[..., 3:] >= 40, a[..., :3], 128)
    return Image.fromarray(cor.astype(np.uint8)).resize((w, h), Image.BICUBIC if modo == "luz" or w / img.width < 5 else Image.LANCZOS)


def folhas_de(nome):
    modo, zoom, formato, tema, quadros = grupos()[nome]
    return modo, formato, tema, arruma(pecas(quadros, modo), zoom, formato)


def refs(nomes):
    fila = []
    for nome in nomes:
        modo, formato, tema, folhas = folhas_de(nome)
        if modo == "liso":
            continue
        for i, folha in enumerate(folhas):
            tela = Image.new("RGB", formato, (0, 0, 0) if modo == "luz" else (128, 128, 128))
            for p, (x, y, w, h) in folha:
                tela.paste(na_folha(p["img"], modo, w, h), (x, y))
            chave = f"ui_{nome}_{i}"
            tela.save(ARTE / f"ref/{chave}.png")
            texto = (LUZ if modo == "luz" else TINTA).format(jogo=JOGO, tema=tema)
            texto += " Square image." if formato == QUADRADO else " Landscape 3:2 image."
            (ARTE / f"gen/{chave}.txt").write_text(texto + "\n")
            fila.append(f"{chave} ref/{chave}.png")
        print(nome, len(folhas), "folhas", sum(len(f) for f in folhas), "peças")
    (ARTE / "fila_ui.txt").write_text("\n".join(fila) + "\n")
    print("total", len(fila))


# ---------------------------------------------------------------- montagem

def vetoriza(rgba, escala, cores=14):
    """Redesenho por regiões de cor: contorno liso e nítido, sem degraus."""
    a = rgba.astype(np.float32)
    pre = np.dstack([a[..., :3] * a[..., 3:] / 255, a[..., 3:]])
    h, w = a.shape[:2]
    pontos = pre.reshape(-1, 4)
    unicas = np.unique(pontos.astype(np.uint8), axis=0)
    if len(unicas) > cores:
        _, rotulo, centros = cv2.kmeans(pontos, cores, None, (3, 40, 0.5), 3, cv2.KMEANS_PP_CENTERS)
        rotulo = rotulo.reshape(h, w)
    else:
        centros = unicas.astype(np.float32)
        rotulo = np.argmin(((pontos[:, None] - centros[None]) ** 2).sum(-1), axis=1).reshape(h, w)
    k = escala * 4
    melhor = np.full((h * k, w * k), -1, np.float32)
    dono = np.zeros((h * k, w * k), np.int32)
    for i in range(len(centros)):
        m = cv2.copyMakeBorder((rotulo == i).astype(np.float32), 2, 2, 2, 2, cv2.BORDER_REPLICATE)
        m = cv2.resize(m, None, fx=k, fy=k, interpolation=cv2.INTER_CUBIC)
        m = cv2.GaussianBlur(m, (0, 0), 0.5 * k)[2 * k:-2 * k, 2 * k:-2 * k]
        troca = m > melhor
        melhor[troca], dono[troca] = m[troca], i
    return despremultiplica(cv2.resize(centros[dono].astype(np.float32), (w * escala, h * escala), interpolation=cv2.INTER_AREA))


def despremultiplica(pre):
    alfa = pre[..., 3:]
    cor = np.where(alfa > 0, pre[..., :3] * 255 / np.maximum(alfa, 1e-3), 0)
    return np.clip(np.dstack([cor, alfa]) + 0.5, 0, 255).astype(np.uint8)


def macia(rgba, escala):
    a = rgba.astype(np.float32)
    pre = np.dstack([a[..., :3] * a[..., 3:] / 255, a[..., 3:]])
    h, w = a.shape[:2]
    pre = np.clip(cv2.resize(pre, (w * escala, h * escala), interpolation=cv2.INTER_CUBIC), 0, 255)
    return despremultiplica(pre)


PLANOS = ("lobby_", "botoes_", "canais", "sala_fundo", "sala_estado", "sala_tamanho", "sala_janela", "carregando", "hud_barras", "hud_paineis", "hud_botoes", "hud_opcoes",
          "itens_janela", "loja_fundo", "loja_paineis", "loja_janelas", "loja_botoes", "resultado")
# Os botões do cliente trazem nos cantos o pedaço da tela em que ficam.
FUNDOS = ("assets/classic/lobby/back.png", "assets/classic/room/back.png", "assets/xfs/shop/store_back/000.png", "assets/classic/lobby/chat.png",
          "assets/classic/lobby/channel.png")


CHAPADOS = ((0, 129, 189), (0, 48, 65))


LISO = {"sala_fundo": (60, 100), "loja_fundo": (95, 135)}


def sem_canto(rgba):
    """Torna transparente o fundo embutido em volta de um botão ou placa."""
    if max(rgba.shape[:2]) > 160:
        return rgba
    a = rgba[..., :3].astype(np.int16)
    h, w = a.shape[:2]
    igual = None
    if rgba[..., 3].min() == 255:
        pontos = [(y, x) for y in (0, 1, h - 2, h - 1) for x in (0, 1, 2, w - 3, w - 2, w - 1)]
        for caminho in FUNDOS:
            b = np.asarray(abre(caminho))[..., :3].astype(np.int16)
            ny, nx = b.shape[0] - h + 1, b.shape[1] - w + 1
            if ny < 1 or nx < 1:
                continue
            erro = sum((np.abs(b[y:y + ny, x:x + nx] - a[y, x]).max(axis=2) > 6).astype(np.int32) for y, x in pontos)
            y, x = np.unravel_index(erro.argmin(), erro.shape)
            if erro[y, x] <= 2:
                igual = np.abs(b[y:y + h, x:x + w] - a).max(axis=2) <= 8
                break
    if igual is None:
        igual = np.min([np.abs(a - np.array(c, np.int16)).max(axis=2) for c in CHAPADOS], axis=0) <= 10
    igual |= rgba[..., 3] == 0
    _, rotulos = cv2.connectedComponents(np.pad(igual.astype(np.uint8), 1, constant_values=1), connectivity=4)
    fora = (rotulos == rotulos[0, 0])[1:-1, 1:-1]
    if fora.mean() > 0.6:
        return rgba
    saida = rgba.copy()
    saida[fora, 3] = 0
    return saida


def recorta(novo, original):
    """Silhueta do próprio desenho novo: o recorte do cliente tem furos no contorno."""
    cinza = np.abs(novo.astype(np.int16) - 128).max(axis=2) < 26
    _, rotulos = cv2.connectedComponents(np.pad(cinza.astype(np.uint8), 1, constant_values=1), connectivity=4)
    dentro = (rotulos != rotulos[0, 0])[1:-1, 1:-1].astype(np.uint8)
    dentro = cv2.morphologyEx(dentro, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
    perto = cv2.dilate((original >= 40).astype(np.uint8), np.ones((9, 9), np.uint8))
    dentro = cv2.erode(dentro * perto, np.ones((3, 3), np.uint8), borderValue=1)
    cor = espalha(novo, cv2.erode(dentro, np.ones((3, 3), np.uint8), borderValue=1) > 0)
    return np.dstack([cor, np.clip(cv2.GaussianBlur(dentro.astype(np.float32), (0, 0), 0.8) * 255, 0, 255).astype(np.uint8)])


def refaz(p, folha, ref, caixa, modo, plano=False, liso=(36, 62)):
    """Um quadro da folha gerada, encaixado no original, já no tamanho final."""
    x, y, w, h = caixa
    rgba = sem_canto(np.asarray(p["img"])) if plano else np.asarray(p["img"])
    W, H_ = p["img"].width * ESCALA, p["img"].height * ESCALA
    novo = cv2.resize(folha[y:y + h, x:x + w], (W, H_), interpolation=cv2.INTER_AREA if w > W else cv2.INTER_CUBIC)
    alvo = cv2.resize(ref[y:y + h, x:x + w], (W, H_), interpolation=cv2.INTER_AREA if w > W else cv2.INTER_CUBIC)
    novo, nota = registra(alvo, novo, 7, 16 if plano else 9, plano)
    alfa = amplia_alfa(rgba[..., 3], W, H_)
    if modo == "luz":
        novo = ajusta_cor(alvo, novo, 9, 0.9)
        if rgba[..., 3].min() == 255:
            return np.dstack([novo, alfa]), nota
        a = np.clip(cv2.resize(rgba[..., 3].astype(np.float32), (W, H_), interpolation=cv2.INTER_CUBIC), 0, 255)
        base = macia(rgba, ESCALA)[..., :3].astype(np.float32)
        t = np.clip((a[..., None] / 255 - 0.12) / 0.25, 0, 1)
        cor = np.clip(novo.astype(np.float32) * 255 / np.maximum(a[..., None], 8), 0, 255) * t + base * (1 - t)
        return np.dstack([cor, a]).astype(np.uint8), nota
    if modo == "recorte":
        return recorta(novo, cv2.resize(rgba[..., 3], (W, H_), interpolation=cv2.INTER_LINEAR)), nota
    solido = cv2.resize((rgba[..., 3] >= 40).astype(np.float32), (W, H_), interpolation=cv2.INTER_LINEAR)
    novo = espalha(novo, sem_vazio(novo, solido, 4, solta=True))
    novo = ajusta_cor(alvo, novo, 14, 1.0 if plano else 0.85, solido)
    if plano:
        novo = liso_do_original(macia(np.asarray(p["img"]), ESCALA)[..., :3], novo, *liso)
    return np.dstack([novo, alfa]), nota


def bandeja(rgba, fundo):
    """Tira a bandeja clara do painel sem furar o traço do ícone.

    O que está ligado à borda e perto do `fundo` vira transparência proporcional."""
    menor, claro = rgba[..., :3].min(axis=2).astype(np.float32), np.maximum(fundo.min(axis=2).astype(np.float32), 1)
    livre = menor >= claro - 70
    _, rotulos = cv2.connectedComponents(np.pad(livre.astype(np.uint8), 1, constant_values=1), connectivity=4)
    fora = (rotulos == rotulos[0, 0])[1:-1, 1:-1]
    a = np.where(fora, np.clip(1.06 * (1 - menor / claro) - 0.06, 0, 1), 1)[..., None]
    cor = np.clip((rgba[..., :3] - claro[..., None] * (1 - a)) / np.maximum(a, 0.02), 0, 255)
    return np.dstack([cor, a * 255]).astype(np.uint8)


def icones_de_clima():
    """Os ícones pequenos usam o mesmo desenho dos grandes do painel."""
    pequeno, grande = "assets/openbound/weather/WeatherIcons.png", "assets/xfs/hud/NativeWeather.png"
    arte = lambda c: np.asarray(Image.open(RAIZ / c.replace("assets/", SAIDA + "/", 1).replace(".png", ".webp")).convert("RGBA"))
    folha, painel, original = arte(pequeno).copy(), arte(grande), np.asarray(abre(pequeno))
    lado, passo = 22 * ESCALA, painel.shape[1] // 7
    # A bandeja é a mesma nos sete quadros: onde não há ícone, é o mais claro.
    fundo = np.max([painel[:, i * passo:(i + 1) * passo, :3] for i in range(7)], axis=0)
    fundo = cv2.dilate(fundo, np.ones((3, 3), np.uint8))
    for coluna, de in enumerate((3, 1, 2, 0, 4, 5, 6)):
        icone = bandeja(painel[:, de * passo:(de + 1) * passo], fundo)
        # Os losangos vermelhos ficam só na beira da bandeja.
        b = round(2.4 * ESCALA)
        icone[:b, :, 3] = icone[-b:, :, 3] = 0
        icone[:, :b // 2, 3] = icone[:, -b // 2:, 3] = 0
        meio = icone.shape[0] // 2
        icone[meio - b:meio + b, :b + 2, 3] = icone[meio - b:meio + b, -b - 2:, 3] = 0
        n, rotulos, dados, _ = cv2.connectedComponentsWithStats((icone[..., 3] > 40).astype(np.uint8), connectivity=8)
        maior = 1 + int(dados[1:, cv2.CC_STAT_AREA].argmax())
        x, y, w, h = dados[maior, :4]
        icone[rotulos != maior, 3] = 0
        icone = icone[y:y + h, x:x + w]
        for linha in range(2):
            tinta = original[linha * 22:linha * 22 + 22, coluna * 22:coluna * 22 + 22]
            ys, xs = np.nonzero((tinta[..., 3] > 40) & (tinta[..., :3].min(axis=2) < 200))
            z = min((np.ptp(xs) + 1) * ESCALA / w, (np.ptp(ys) + 1) * ESCALA / h, (lado - 2) / w, (lado - 2) / h)
            novo = np.asarray(Image.fromarray(icone).resize((round(w * z), round(h * z)), Image.LANCZOS)).copy()
            if linha:
                novo[..., :3] = cv2.cvtColor(novo[..., :3], cv2.COLOR_RGB2GRAY)[..., None]
            celula = np.zeros((lado, lado, 4), np.uint8)
            cx, cy = (xs.min() + xs.max() + 1) / 2 * ESCALA, (ys.min() + ys.max() + 1) / 2 * ESCALA
            x0 = int(np.clip(round(cx - novo.shape[1] / 2), 0, lado - novo.shape[1]))
            y0 = int(np.clip(round(cy - novo.shape[0] / 2), 0, lado - novo.shape[0]))
            celula[y0:y0 + novo.shape[0], x0:x0 + novo.shape[1]] = novo
            folha[linha * lado:(linha + 1) * lado, coluna * lado:(coluna + 1) * lado] = celula
    catalogo = json.loads(CATALOGO.read_text())
    escreve(pequeno, folha, ESCALA, catalogo)
    # O eclipse é preto; na referência o furo do recorte virou o cinza do fundo.
    fila = "assets/xfs/hud/WeatherIcons.png"
    icones, cru = arte(fila).copy(), np.asarray(Image.open(RAIZ / fila).convert("RGBA"))
    furo = ((tapa_furos(cru)[..., 3] > 0) & (cru[..., 3] == 0)).astype(np.float32)
    peso = np.clip(cv2.resize(cv2.dilate(furo, np.ones((3, 3), np.uint8)), icones.shape[1::-1], interpolation=cv2.INTER_CUBIC), 0, 1)
    cinza = np.ptp(icones[..., :3].astype(int), axis=2) < 24
    peso = np.where(cinza & (icones[..., :3].max(axis=2) < 190), peso, 0)[..., None]
    icones[..., :3] = (icones[..., :3] * (1 - peso)).astype(np.uint8)
    escreve(fila, icones, ESCALA, catalogo)
    CATALOGO.write_text(json.dumps(catalogo, indent=1, ensure_ascii=False, sort_keys=True) + "\n")


def repete_vertical(img, original, faixa=0.06):
    """Colunas rolam sem emenda: as pontas voltam ao original ampliado."""
    h = img.shape[0]
    n = max(2, round(h * faixa))
    t = np.ones(h, np.float32)
    t[:n], t[-n:] = np.linspace(0, 1, n), np.linspace(1, 0, n)
    t = t[:, None, None]
    return (img * t + original * (1 - t)).astype(np.uint8)


ROLAM = ("clima_",)
ESTAVEIS = ("random", "jewel_corpos", "thor", "sala_mobiles")


def estabiliza(final, original, celulas):
    """Animação sem cintilação: o que não muda entre quadros usa a mesma pintura."""
    mestres = []
    for x0, y0, x1, y1 in celulas:
        o = original[y0:y1, x0:x1].astype(np.int16)
        s = np.s_[y0 * ESCALA:y1 * ESCALA, x0 * ESCALA:x1 * ESCALA]
        achado = None
        for mo, mf in mestres:
            if mo.shape != o.shape:
                continue
            muda = np.abs(mo - o).max(axis=2) > 10
            visivel = max(1, np.count_nonzero(o[..., 3] | mo[..., 3]))
            parte = np.count_nonzero(muda) / visivel
            if parte < 0.55 and (achado is None or parte < achado[0]):
                achado = (parte, muda, mf)
        if achado is None:
            mestres.append((o, final[s].copy()))
            continue
        m = cv2.dilate(achado[1].astype(np.uint8), np.ones((3, 3), np.uint8)).astype(np.float32)
        m = np.clip(cv2.resize(m, (o.shape[1] * ESCALA, o.shape[0] * ESCALA), interpolation=cv2.INTER_LINEAR), 0, 1)[..., None]
        final[s] = (final[s] * m + achado[2] * (1 - m) + 0.5).astype(np.uint8)


def monta_grupo(nome):
    cv2.setNumThreads(2)
    catalogo, acumulado, notas = {"assets": {}}, {}, []
    if nome:
        modo, formato, _, folhas = folhas_de(nome)
        for i, itens in enumerate(folhas):
            gerada = ref = None
            if modo != "liso":
                arquivo = folha_gerada(f"ui_{nome}_{i}")
                if not arquivo.exists():
                    print("FALTA", arquivo.name)
                    continue
                ref = np.asarray(Image.open(ARTE / f"ref/ui_{nome}_{i}.png").convert("RGB"))
                gerada = np.asarray(Image.open(arquivo).convert("RGB").resize(formato, Image.LANCZOS))
                gerada, _ = registra(ref, gerada, 12, 30 if nome.startswith(PLANOS) else 22, nome.startswith(PLANOS))
            for p, caixa in itens:
                if modo == "liso":
                    a = np.asarray(p["img"])
                    grande = max(a.shape[:2]) > 200 and len(np.unique(a.reshape(-1, 4), axis=0)) > 40
                    novo = macia(a, ESCALA) if grande else vetoriza(a, ESCALA)
                else:
                    novo, nota = refaz(p, gerada, ref, caixa, modo, nome.startswith(PLANOS), LISO.get(nome, (36, 62)))
                    if nota < 0.5:
                        notas.append((round(nota, 2), nome, i, p["destinos"][0][0].split("/")[-1], p["destinos"][0][1]))
                    if nome.startswith(ROLAM):
                        novo = repete_vertical(novo, macia(np.asarray(p["img"]), ESCALA))
                for caminho, (x0, y0, x1, y1), janela in p["destinos"]:
                    w, h = abre(caminho).size
                    if caminho not in acumulado:
                        acumulado[caminho] = [np.zeros((h * ESCALA, w * ESCALA, 4), np.float32), np.zeros((h * ESCALA, w * ESCALA), np.float32)]
                    soma, peso = acumulado[caminho]
                    s = np.s_[y0 * ESCALA:y1 * ESCALA, x0 * ESCALA:x1 * ESCALA]
                    m = np.ones(novo.shape[:2], np.float32)
                    if janela:
                        from montar_mapas import pena
                        m = pena(*novo.shape[:2], (x0 == 0, y0 == 0, x1 == w, y1 == h), round(min(novo.shape[:2]) * 0.09))
                    soma[s] += novo.astype(np.float32) * m[..., None]
                    peso[s] += m
        for caminho, (soma, peso) in acumulado.items():
            grava(caminho, soma, peso, catalogo, [q[1] for q in grupos()[nome][4] if q[0] == caminho] if nome in ESTAVEIS else None)
        acumulado.clear()
        print(nome, "ok", flush=True)
    return catalogo["assets"], notas


def montar(nomes):
    from multiprocessing import Pool
    catalogo = json.loads(CATALOGO.read_text()) if CATALOGO.exists() else {"version": 1, "assets": {}}
    notas = []
    with Pool(5) as fila:
        for novos, baixas in fila.imap_unordered(monta_grupo, nomes):
            catalogo["assets"].update(novos)
            notas += baixas
    CATALOGO.write_text(json.dumps(catalogo, indent=1, ensure_ascii=False, sort_keys=True) + "\n")
    for n in sorted(notas):
        print("baixa", *n)


def grava(caminho, soma, peso, catalogo, celulas=None):
    original = np.asarray(abre(caminho))
    final = np.clip(soma / np.maximum(peso, 1e-6)[..., None] + 0.5, 0, 255).astype(np.uint8)
    fora = peso == 0
    if fora.any():
        final[fora] = macia(original, ESCALA)[fora]
    if celulas:
        estabiliza(final, original, celulas)
    opaca = final[..., 3].min() == 255
    escreve(caminho, final[..., :3] if opaca else final, ESCALA, catalogo)


def escreve(caminho, pixels, escala, catalogo, arquivo=None, qualidade=94):
    destino = arquivo or caminho.replace("assets/", SAIDA + "/", 1).rsplit(".", 1)[0] + ".webp"
    saida = RAIZ / destino
    saida.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(pixels).save(saida, quality=qualidade, method=6, exact=True)
    importa = saida.with_name(saida.name + ".import")
    if not importa.exists():
        importa.write_text('[remap]\n\nimporter="image"\n')
    w, h = abre(caminho).size if caminho in _abertas else Image.open(RAIZ / caminho).size
    catalogo["assets"][caminho] = {"file": destino, "size": [w, h], "scale": escala, "sha256": hashlib.sha256((RAIZ / caminho).read_bytes()).hexdigest()}


def fonte():
    """Alfabeto da loja: a letra do design system nas mesmas células 8×12."""
    from PIL import ImageDraw, ImageFont
    escala, sobra = 4, 4
    catalogo = json.loads(CATALOGO.read_text())
    original = "assets/xfs/shop/font/ascii.png"
    base = np.asarray(abre(original))
    folha = vetoriza(base, escala)
    letra = ImageFont.truetype(str(RAIZ / "assets/design/fonts/Rubik.ttf"), round(11.6 * escala * sobra))
    letra.set_variation_by_axes([460])
    for codigo in range(33, 127):
        x, y, texto = codigo % 16 * 8, codigo // 16 * 12, chr(codigo)
        ink = letra.getbbox(texto, anchor="ls")
        largo = max(1, ink[2] - ink[0])
        tela = Image.new("L", (largo + 8, 12 * escala * sobra), 0)
        ImageDraw.Draw(tela).text((4 - ink[0], round(9.6 * escala * sobra)), texto, font=letra, fill=255, anchor="ls")
        cabe = min(largo * 0.84, 5.5 * escala * sobra)
        w = max(1, round((largo + 8) * cabe / largo / sobra))
        tela = tela.resize((w, 12 * escala), Image.LANCZOS)
        celula = Image.new("L", (8 * escala, 12 * escala), 0)
        celula.paste(tela, (max(0, round((6 * escala - w) / 2)), 0))
        s = np.s_[y * escala:(y + 12) * escala, x * escala:(x + 8) * escala]
        folha[s] = np.dstack([np.full((12 * escala, 8 * escala, 3), 255, np.uint8), np.asarray(celula)])
    escreve(original, folha, escala, catalogo, qualidade=100)
    catalogo["assets"][original.replace("shop", "result")] = dict(catalogo["assets"][original]) if (RAIZ / original.replace("shop", "result")).exists() else None
    catalogo["assets"] = {k: v for k, v in catalogo["assets"].items() if v}
    CATALOGO.write_text(json.dumps(catalogo, indent=1, ensure_ascii=False, sort_keys=True) + "\n")


if __name__ == "__main__":
    if sys.argv[1] in ("fonte", "clima"):
        sys.exit(fonte() if sys.argv[1] == "fonte" else icones_de_clima())
    todos = list(grupos())
    escolha = [n for n in todos if len(sys.argv) < 3 or any(n.startswith(a) for a in sys.argv[2:])]
    {"refs": refs, "montar": montar}[sys.argv[1]](escolha)
