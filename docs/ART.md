# Imagens originais do protótipo

## Piloto e tiros 0.6.2

GPT Images gerou pilot_seated.png e projectile_heads.png. Figura completa
substitui corpo/cabeça separados; seis cabeças constantes, chamas de recortes
HD preservados e efeitos contínuos resolvem deformação entre quadros. Prompts
completos em assets/hd/PILOT_SHOTS_PROMPTS.md; origens/hashes em GENERATION.json
/atlas_regions.json. PNGs/áudio originais e antigos derivados preservados.
Prévia GPU docs/projectiles; detalhes em sdd/PILOT_SHOTS_FIX_0_6_2.md.

## Correção de animação 0.6.1

Atlas anteriores de mobile variavam anatomia e misturavam efeitos com corpo.
Agora `mobile_parts.png` separa cinco peças constantes, geradas com GPT Images
a partir de heroes; prompts em `assets/hd/ANIMATION_PROMPTS.md`.
O render articula peças/piloto com pivôs fixos e relógio contínuo.
Prévia GPU/vídeo em `docs/animation`; ver `docs/sdd/ANIMATION_FIX_0_6_1.md`.
Tiros/Fx HD anteriores preservados. Original e derivado PNG intactos.

## Entrega anterior em alta definição 0.6

Bigfoot, Mage, piloto, projéteis e explosões usam versões redesenhadas pelo
**GPT Images integrado**, preservando a aparência clássica escolhida pelo usuário.
Fontes em `assets/hd`, prompts completos em `GENERATION.json`, dimensões/hashes/
recortes em `atlas_regions.json`. PNGs originais permanecem intactos e servem
como referência geométrica/fallback; sons não mudaram. Atlas HD têm menos
quadros distintos, conservando estados e duração. Não alegar restauração exata.
Capturas reais em1920×1080 em `docs/hd`; detalhes em `docs/sdd/HD_ASSETS_0_6.md`.

## Atualização de arte/áudio 0.4–0.5

Bigfoot e Mage usam atlas/piloto/projéteis originais do pacote recebido. Ambos
agora têm efeitos e seis sons originais. T2 Bigfoot usa Armor/Flame2 conforme
chamada C# executada. Hashes e fontes em assets/openbound. As seções sobre arte
inteiramente gerada/sintetizada abaixo descrevem o baseline0.2, preservado como
histórico; cenário e Escaravelho continuam usando essa arte.

## Bigfoot — versão 0.3

Bigfoot, Bullet1/2/3 e Body/Basic + Hat/Basic do piloto foram copiados do pacote
fornecido pelo usuário, sem editar PNGs. Fonte, avisos e hashes estão em
`assets/openbound/ATTRIBUTION.md` e `SOURCE_MANIFEST.json`. Quadros e offsets do
piloto seguem o fork OpenBound. Imagens geradas abaixo continuam no cenário e
nos dois veículos anteriores.

Geradas com a ferramenta integrada **GPT Images**. Os PNGs finais foram copiados para `assets/art/` e são consumidos pelo projeto. Os originais não foram sobrescritos. A engine enquadra os veículos por regiões de textura; não houve edição raster dos arquivos.

Na versão 0.2, os mesmos PNGs recebem inclinação, recuo, reação ao dano e
destruição por transformações. Rodas, canhão, carga, bússola, clarão, detritos e
fumaça são desenhados em `scripts/battle_art.gd`. O metal do HUD usa gradientes
em memória. Não foram incorporados sprites, skins, código ou áudio do OpenBound.

## background.png

Prompt: Original 2D side-view artillery game background, wide landscape 1536x1024. Lush floating-island valley panorama in friendly nostalgic early-2000s cartoon game aesthetic, painterly cel-shaded anime videogame environment, aquamarine mist, layered distant floating limestone islands and small waterfalls, soft turquoise sky, warm ivory cumulus clouds, tiny distant red-roof windmill far left, green grass and pink flowers on distant ledges. Main playable ground is rendered separately by game, so NO foreground ground or platform, no characters, no tanks, no text. Keep middle 65 percent airy and uncluttered to read projectile arcs. Crisp decorative detail on distant edges, bright peaceful afternoon, wide composition.

## scarab.png

Prompt: Single ORIGINAL small cobalt-and-teal beetle-inspired artillery rover game sprite, strict 2D side view facing RIGHT. Friendly 2000s cartoon videogame sprite, ivory circular cockpit with tiny goggled pilot, two chunky black rubber wheels along horizontal baseline, rounded blue armor plates, brass rivets, small antenna with teal pennant. Short cannon level pointing right, compact rounded silhouette, vivid colors, crisp dark outlines, hand-painted cel shading. Entire vehicle centered with generous transparent padding. No ground, no shadow backdrop, no text or other items. Suitable for 100px-wide render. Actual transparent background.

## tortoise.png

Prompt: Single ORIGINAL small amber-and-rust tortoise-inspired artillery rover game sprite, strict 2D side view facing RIGHT. Friendly 2000s cartoon videogame sprite matching blue beetle artillery rover, ivory circular cockpit with tiny goggled pilot, two chunky black rubber wheels along horizontal baseline, rounded orange turtle-shell armor plates, brass rivets, tiny red pennant. Short cannon level pointing right, compact rounded silhouette, vivid colors, crisp dark outlines, hand-painted cel shading. Entire vehicle centered with generous transparent padding. No ground, no shadow backdrop, no text or other items. Suitable for 100px-wide render. Actual transparent background.

Terreno, canhão móvel, partículas, mira, barras e menus são desenhados pela engine. Os efeitos sonoros são sintetizados por `scripts/sound.gd`. Não foram reutilizados sprites, áudio ou código do Gunbound ou dos repositórios pesquisados.

## Composição0.6.3

Nenhuma imagem nova gerada/editada. Corrigidos tamanho relativo, assento,
proporção das peças e camadas no rig; referência é o conjunto original.
Comparação GPU e prévias em docs/composition; tiros aprovados preservados.

## Perfil0.6.4

GPT Images editou pilot_seated.png para esconder totalmente a perna distante.
Novo pilot_side.png1254×1254 RGBA, pixels/alpha copiados intactos. Fonte anterior
preservada; metadados conservam registro para não mover assento/mãos.
Prompt/origem em assets/hd/SIDE_PILOT_PROMPT.md. Scarab/tortoise são históricos
inativos e excluídos do aplicativo; apenas Bigfoot/Mage estão no jogo.

## Novos gráficos (24/12/2026)

As imagens em `assets/hd/beta` são derivadas das originais do cliente, refeitas com
GPT Images e alinhadas a elas. Os pedidos e as folhas geradas estão em
`assets/design/source/folhas`. A fonte Rubik usa a licença OFL em
`assets/licenses/RUBIK_OFL.txt`. Método em [DESIGN_SYSTEM](sdd/DESIGN_SYSTEM.md).
