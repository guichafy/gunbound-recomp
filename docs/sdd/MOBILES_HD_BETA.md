# Novos gráficos em beta — REQ-HD-BETA / ADR-HD-BETA

## Contrato

Configurações do lobby e da sala ganham “New Graphics (beta)”, em português
“Novos gráficos (beta)”. A opção (`Options.new_graphics`) vem desligada e é
salva com as demais. Ela é a chave única dos novos gráficos do jogo: cada
redesenho futuro (mobiles, tiros, cenário, interface) deve segui-la, sem
criar outra opção. O que não tem arte nova continua com a atual.

Este documento trata do corpo, dos tiros e das explosões dos 16 mobiles. As
telas, os mapas e os avatares estão em [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md).
Ligada, `ClassicSprite.set_beta` troca a textura do corpo, a densidade e o
filtro. Desligada, devolve os mesmos recursos que estavam em uso.
O Nak não herda de `ClassicSprite` e tem `set_beta` próprio. Em Nak e Grub, a
luz do casco (`CharacterSpritesheetLight.png`, campo `light` do catálogo) troca
junto com o corpo.

Cada corpo novo ocupa de 49 a 268 MB de memória de vídeo. Por isso
`Game.shown_mobiles` diz quais mobiles a tela desenha (os atores da partida, os do
loading ou as duas figuras da sala) e `Game.apply_mobile_bodies` liga o corpo só
neles. Lobby e loja não carregam nenhum. A carta Random não tem corpo novo.

Sala e loading só desenham o idle e usam `Idle.png`, com os mesmos pixels da folha
completa e 4 a 10% do tamanho. O campo `idle` do catálogo lista os quadros, e
`MobileSprite.sheet_frames` leva cada quadro nativo à sua célula. O Grub tem também
`IdleLight.png`; no Nak a luz do casco é vazia nesses quadros. Durante o loading,
`BetaArt.request` lê as folhas completas em segundo plano para a batalha.
`Game.take_battle_sheets` as recolhe antes de a tela mudar: no Godot 4.7.2,
`load_threaded_get` executa os redesenhos pendentes enquanto espera, e um deles
recolhia a mesma folha no meio da troca de corpo. O jogo fechava se a leitura não
terminasse a tempo.
Ao mudar um `CharacterSpritesheet.png`, rode `python3 scripts/build_mobile_idle_hd.py`.
`test_mobiles_hd_beta` falha se a faixa não vier da folha em uso.

`MobileLooks` declara a pasta em `beta`. `mobile_beta_art.gd` valida
catálogo, hash do `frames.json`, grade e tamanho. Qualquer divergência
mantém o original daquele mobile.

Não mudam: poses, tempos EPA, pivôs, contato, piloto, avatares, retratos da
sala, física, dano e CPU. A regra não lê a apresentação.

## Tiros e explosões

Plano aprovado em 23/12/2026, em quatro lotes: Bigfoot e Dragon (prova);
Armor, Trico, Boomer e Nak; Mage, ASate, Lightning, JD, Aduka e Knight;
Ice, Turtle, Raon e Grub. Clima, tornado, raio do Thor, itens e Jewel ficam fora.

O `catalog.json` do mobile lista as folhas novas em `sheets`, cada uma com
tamanho, escala e os dados da folha nativa. `BetaArt.load_shots` valida uma a
uma; a que divergir mantém a arte atual. `ClassicSprite.set_beta_shots` troca
textura e densidade e, ao desligar, devolve o que havia antes (no Bigfoot, a
suavização 4× da ADR-115). `Game.apply_mobile_art` liga os tiros só para os
mobiles da partida.

A arte é do GPT Images (nove imagens no lote 1, 22 no lote 2, 23 no lote 3 e 24 no lote 4, em `source/`),
salvo onde está dito abaixo. O montador está em `source/tools/tiros/`.

Bigfoot, oito folhas:

- Bombas: uma imagem para cada posição do entalhe e da placa, encaixada na caixa
  do quadro nativo.
- Brilhos: mesma direção, área e energia somada do original.

Dragon, seis folhas e uma tira:

- S1 e S2 não têm corpo: são as faíscas de `dragon_sparks.gd`. `Sparks.png` traz
  os mesmos oito quadros da linha usada em `CrashTexture`. `set_art` troca só a
  textura; posição, giro, tamanho e sorteio são os mesmos. O Mage não muda.
- Orbe do SS: cinco quadros, com a cor média aproximada da original.
- Filhotes: seis peças constantes (corpo, olho fechado, duas asas, perna)
  encaixadas nos 41 quadros. Nos 18 primeiros, a saída do portal usa a mesma
  linha de corte e a mesma transparência do original.
- Portal (`SSChildLight`): ampliação suave do original, sem redesenho.

Lote 2, 33 folhas. `lote2.py` monta e `refs2.py` guarda referências e pedidos:

- Armor, oito: projéteis e luzes, míssil do SS fechado, abrindo e girando, e
  três explosões. A `SSFlame` fica de fora porque o jogo não a desenha.
- Trico, dez: esferas com a luz somada, orbe do SS, roda e rosto de fogo do SS
  e as explosões. As duas primeiras são as mesmas do Armor também no original.
- Boomer, sete: bumerangue vermelho, clarão, bumerangue dourado, explosões e a
  cruz do SS.
- Nak, oito: bolas, raios, mini Nak do SS e explosões. O brilho do tiro 1 e o
  redemoinho do S2 no subsolo já eram difusos: são ampliação suave do original.

Algumas células nativas (SS do Armor, do Trico e do Boomer) têm uma linha branca
de um pixel no rodapé, visível no céu escuro. A arte nova não copia essa linha.

Lote 3, 33 folhas e oito texturas de efeito. `lote3.py` monta; `refs3.py` guarda
referências e pedidos; `circulos.py` e `selo.py` desenham os círculos do SS:

- Mage, quatro: orbe do SS, duas explosões e o círculo do SS. O feixe dos tiros 1
  e 2 é a mesma textura com contorno mais nítido.
- ASate, seis: brilho, átomo e três explosões. O satélite (verde, e vermelho ao
  atirar) é novo; o feixe dos filhos usa a mesma textura do Mage.
- Lightning, seis: esfera, pássaro, explosões e o selo do SS, mais o raio que
  desce do céu.
- JD, sete: esferas, prisma com halo e três explosões. A `SSFlame` fica de fora
  porque o jogo não a desenha.
- Aduka, seis: bola, faísca, criatura dos tiros 2 e SS e a explosão. O raio do
  Thor continua original.
- Knight, quatro: brilho e cruz da guia. Espadas, arcos e cometas dos satélites
  são novos.

Círculos do SS por código: no Mage, a roda, os anéis e o giro das runas foram
medidos nos 30 quadros; os 14 símbolos foram redesenhados em traço simples a
partir da soma das repetições, porque têm cerca de 9 pixels e não são legíveis no
original. No Lightning, o selo parado foi reconstruído do quadro mais limpo e os
raios seguem os do original.

`effects`, no catálogo, lista as texturas que não estão em `frames.json`.
`BetaArt.load_effects` as valida; `set_art` (Mage, ASate, Knight e raio do
Lightning) troca a textura e devolve a do cliente ao desligar.

Brilhos simples (ASate 1 e 2, Knight 1 e 2) e restos quase transparentes de
explosão são ampliação suave do original.

Lote 4, 34 folhas e uma textura de efeito. `lote4.py` monta; `refs4.py` guarda
referências e pedidos; `gelo.py` desenha o círculo do SS do Ice:

- Ice, oito: pedras de gelo e floco do SS, duas explosões e o círculo de letras.
  O disco do S2 é por código.
- Turtle, sete: bolha do SS, filhotes e quatro explosões, e a água dos tiros 1 e 2
  (`WaterEffect.png`), em `effects`.
  A `Bullet1.png`, coberta pela água no jogo, é só ampliação suave.
- Raon, dez: bombas giratórias, robô, minas, três explosões e o baú, que o jogo usa
  como cristal do JD. A antena das minas e as luzes do baú são por código, para
  piscar e balançar como no original.
- Grub, nove: esferas de vidro com as luzes somadas, galáxia do SS e quatro
  explosões.

O cristal do JD é desenhado pelo sprite do Raon. Em partida com JD e sem Raon,
`set_beta_shots(true, ["crystal.png"])` carrega só essa folha.

O círculo do Ice soma os quadros mais legíveis do original, cada um desfeito do
próprio giro. O desenho limpo volta a cada quadro no ângulo dele.

Explosões do lote 1: seis fases por explosão. Nos quadros entre elas, uma fase se
deforma na outra. A silhueta, a opacidade e a cor de base seguem cada quadro nativo.

## Corpos por poses-chave

Pedido de 23/12/2026: o corpo dos 14 mobiles restantes, em lotes pequenos com
aprovação. Lote 1: Armor, Trico e Ice. O montador está em `source/tools/corpos/`,
as imagens em `source/corpos/` e os pedidos em `source/prompts/corpo_*.txt`.

1. O GPT Images redesenha o quadro inicial (mestre) e 60 poses do próprio mobile,
   em cinco folhas de 12. O mestre acompanha cada pedido para manter a identidade.
   As poses são escolhidas para cobrir bem os quadros; a última folha é escolhida à
   mão, olhando o resultado.
2. Cada quadro nativo recebe a pose mais parecida, deformada pelo movimento medido
   entre os dois desenhos originais. Trocar de pose tem custo, maior em momentos
   quietos, para não haver pulo.
3. Onde uma parte ainda difere (olho, canhão, cauda), ela vem de outra pose.
4. A silhueta é limitada pela nativa. Fumaça e respingos que nenhuma pose tem são o
   original ampliado com suavidade.
5. Poses do GPT que divergiram do original (olho fechado onde há pupila, arma ou
   viseira fora do lugar) foram vetadas (`VETO` em `monta.py`).

`pulos.py` compara a mudança entre quadros vizinhos: 0,068 no Armor novo contra 0,070
no original, 0,071 contra 0,071 no Trico e 0,069 contra 0,074 no Ice.

Lote 2: Boomer, ASate, Turtle e Knight, com 60 poses cada (84 no Boomer, por causa do
bumerangue em voo e do capacete quase fechado com pouca vida). Novidades do montador:

- Cada pose é alinhada pelo centro antes do ajuste fino, porque o GPT desenhou algumas
  células da Turtle cinco pixels para o lado.
- `COR`: em trechos com brilho gradual (Knight usando item, carga laranja do ASate) e nos
  destroços, a parte suave da luz vem do original.
- `SO`: no piscar da Turtle, só entram as poses de olho aberto e semicerrado.

Mudança entre quadros vizinhos, novo contra original: Boomer 0,091 e 0,089; ASate 0,092
e 0,092; Turtle 0,050 e 0,052; Knight 0,061 e 0,066.

Lote 3: Raon (108 poses), Lightning (84), JD (96) e Aduka (96). Precisam de mais poses
porque se desmontam ao levar dano. Folhas escolhidas à mão refizeram o bocal quebrado do
Raon, o garfo partido do Lightning, o bauzinho azul que o JD solta ao usar item e as patas
do fundo do Aduka. Novidades do montador:

- `TOM`: a esteira do Lightning volta ao marrom medido no original.
- `ORIG`: as esferas verdes translúcidas (quadros 423–447 do JD e 420–444 do Lightning)
  são o original ampliado. Nenhuma pose do jogo usa esses quadros.
- `pares.py` põe nativo e novo lado a lado, no mesmo enquadramento.

Mudança entre quadros vizinhos, novo contra original: Raon 0,092 e 0,090; Lightning 0,063
e 0,066; JD 0,077 e 0,077; Aduka 0,107 e 0,110.

Lote 4, o último: Mage (96 poses), Nak (120) e Grub (108). Novidades do montador:

- Mage: o original recolore as duas luzinhas a cada fase da animação. As poses foram
  desenhadas em rosa (`rosa`) e `luzinhas` devolve a cor de cada quadro.
- Nak: a esfera da carga (243–250 e 374–381) é translúcida. `esfera` a mantém como original
  ampliado, atrás das pétalas novas.
- Grub: as faixas da barriga são translúcidas no original. As poses foram desenhadas opacas
  (`opaco`) e `translucido` devolve a transparência de cada quadro.
- Grub: `parafuso.py` mede o centro e o ângulo da fenda do mostrador em cada quadro. A
  fenda vem do desenho-mestre, girada nesse ângulo.
- `luz.py` amplia a luz do casco de Nak e Grub na grade nativa. No Grub, ela é recortada
  pelas listras do corpo novo. `luzpar.py` compara as duas versões com a luz somada.

Mudança entre quadros vizinhos, novo contra original: Mage 0,056 e 0,059; Nak 0,094 e
0,090; Grub 0,089 e 0,090.

## Origem da arte

O usuário autorizou o envio dos sprites nativos de Dragon e Bigfoot e da
imagem do Nak HD ao GPT Images, pelo Codex CLI. As imagens, os prompts e o
código de montagem estão em `assets/hd/beta/mobiles/source/`, fora do pacote.
Os scripts guardam os caminhos da máquina em que foram executados.

1. Cada mobile virou peças constantes: tronco, cabeças, asas, perna e cauda
   no Dragon; chassi, pneus, olho, hastes, lançador e tampa no Bigfoot.
2. As peças foram encaixadas em cada quadro nativo por otimização, com
   limite de ângulo e juntas ligadas. Um refino aproxima quadros vizinhos
   que são quase iguais no original.
3. O resultado foi gravado na mesma grade nativa, em densidade 3×.

O olho do Bigfoot segue o original: pálpebra azul, globo branco, pupila
preta à frente e três estados (aberto, semicerrado, fechado). A primeira
versão tinha interpretado o olho como cúpula branca. A pupila do Dragon
gira durante o dano na direção medida em cada quadro. As rodas giram 3 gomos
por ciclo ao andar e 6 com pouca vida. Neste último caso, só a roda da frente
permitiu medir. A de trás acompanha a da frente.

## Validação local (22/12/2026)

- `test_mobiles_hd_beta`: opção, troca e retorno, grade, pivôs, catálogos
  inválidos, painel, cancelar e salvar.
- `tests/capture_mobiles_hd_beta.gd`: sala e batalha com a janela pedida em
  2560×1440 e quadro útil de 2304×1440. Imagens em `docs/mobiles-hd-beta/`.
- App macOS exportado e assinado no worktree. O beta liga a partir do PCK e o
  smoke do pacote passou. Esse app não contém mudanças ainda sem commit de outras frentes.
- Memória de vídeo na época: cerca de 277 MB a mais com a opção ligada no desktop.

## Validação dos tiros (23/12/2026)

- `test_mobiles_hd_beta` (152), `test_dragon_shots` (61) e as suítes vizinhas: 827
  verificações em dez suítes, sem falhas.
- `tests/capture_new_graphics_shots.gd -- <2|14>`: S1, S2 e SS em 2560×1440, cada
  instante desenhado com a opção desligada e ligada. Recortes em 100% em
  `docs/mobiles-hd-beta/tiros-bigfoot.png` e `tiros-dragon.png` (acima, atual;
  abaixo, novo).
- No Mac usado, ligar os tiros levou 109 ms e 34 MB no Bigfoot e 169 ms e 66 MB no
  Dragon. Ao voltar para a sala, a memória é liberada.
- App não reexportado nesta etapa. Bateria completa e partidas ficam para o CI.

Lote 2, no mesmo dia:

- 13 suítes curtas, 6692 verificações, sem falhas; 304 em `test_mobiles_hd_beta`.
- S1, S2 e SS dos quatro em 2560×1440, com o SS do Nak atingindo o alvo e o
  míssil do Armor e o bumerangue dourado abertos. Recortes em 100% em
  `tiros-armor.png`, `tiros-trico.png`, `tiros-boomer.png` e `tiros-nak.png`.
- Carga e memória dos tiros: Armor 158 ms e 59 MB; Trico 380 ms e 133 MB;
  Boomer 99 ms e 62 MB; Nak 158 ms e 59 MB. A medição devolveu quase tudo ao
  desligar (até 9 MB restantes no Trico, no mesmo quadro).

Lote 3, no mesmo dia:

- 19 suítes curtas, 8338 verificações, sem falhas; 529 em `test_mobiles_hd_beta`.
  Os seis testes do manifesto de assets também passaram.
- S1, S2 e SS dos seis em 2560×1440, do disparo ao fim da explosão. Recortes em
  100% em `tiros-mage.png`, `tiros-asate.png`, `tiros-lightning.png`,
  `tiros-jd.png`, `tiros-aduka.png` e `tiros-knight.png`.
- A captura agora espera os satélites atirarem, sorteia de novo até o alvo caber
  no recorte sem coluna de clima e usa um adversário de corpo original.
- Carga e memória dos tiros: Mage 366 ms e 128 MB; Lightning 212 ms e 109 MB; JD
  121 ms e 50 MB; ASate 90 ms e 39 MB; Knight 36 ms e 16 MB; Aduka 27 ms e 13 MB.
  Ao desligar, sobraram até 12 MB no Mage, no mesmo quadro.

Lote 4, no mesmo dia:

- 21 suítes curtas, 21479 verificações, sem falhas; 684 em `test_mobiles_hd_beta`.
  Os 14 testes Python de manifesto e do Grub também passaram.
- S1, S2 e SS dos quatro em 2560×1440, do disparo ao fim da explosão, e o JD de novo
  por causa do cristal. Recortes em 100% em `tiros-ice.png`, `tiros-turtle.png`,
  `tiros-raon.png`, `tiros-grub.png` e `tiros-jd.png`.
- Carga e memória dos tiros: Ice 208 ms e 130 MB; Turtle 139 ms e 85 MB; Raon 134 ms
  e 58 MB; Grub 274 ms e 137 MB. Ao desligar, sobraram até 10 MB no Ice, no mesmo quadro.

Corpos, lote 1 (Armor, Trico e Ice), no mesmo dia:

- 21 suítes curtas, 7198 verificações, sem falhas; 745 em `test_mobiles_hd_beta`.
  Os seis testes do manifesto de assets também passaram.
- Sala e batalha em 2560×1440 (`tests/capture_mobiles_hd_beta.gd -- 4 5 <pasta>`).
  Recortes em 100% em `corpo-armor.png`, `corpo-trico.png` e `corpo-ice.png`
  (acima, atual; abaixo, novo).
- Carga e memória do corpo: Bigfoot 209 ms e 123 MB; Armor 277 ms e 247 MB; Trico
  251 ms e 126 MB; Ice 234 ms e 119 MB; Dragon 277 ms e 154 MB. Com a opção ligada,
  escolher na sala um mobile de corpo novo tem essa pausa (resolvido em 01/01/2027, abaixo).
- Na batalha Armor contra Trico, a opção ligada somou 555 MB, com corpos e tiros.

Corpos, lote 2 (Boomer, ASate, Turtle e Knight), no mesmo dia:

- 21 suítes curtas, 4406 verificações, sem falhas; 817 em `test_mobiles_hd_beta`. Os
  seis testes do manifesto de assets também passaram.
- Sala e batalha em 2560×1440. Recortes em `corpo-boomer.png`, `corpo-asate.png`,
  `corpo-turtle.png` e `corpo-knight.png`.
- Carga e memória do corpo: Boomer 155 ms e 84 MB; ASate 107 ms e 49 MB; Turtle 198 ms
  e 71 MB; Knight 210 ms e 101 MB.

Corpos, lote 3 (Raon, Lightning, JD e Aduka), em 24/12/2026:

- 27 suítes curtas, 5651 verificações, sem falhas; 889 em `test_mobiles_hd_beta`. Os
  testes Python do manifesto e dos assets de Raon, Lightning e Aduka também passaram.
- Sala e batalha em 2560×1440. Recortes em `corpo-raon.png`, `corpo-lightning.png`,
  `corpo-jd.png` e `corpo-aduka.png`.
- Carga e memória do corpo: Raon 157 ms e 78 MB; Lightning 288 ms e 193 MB; JD 231 ms
  e 153 MB; Aduka 133 ms e 70 MB.

Corpos, lote 4 (Mage, Nak e Grub), no mesmo dia:

- 31 suítes curtas, 26086 verificações, sem falhas; 964 em `test_mobiles_hd_beta`. Os 30
  testes Python do manifesto e dos assets de Mage, Grub e mobiles originais também passaram.
- Sala e batalha com a janela pedida em 2560×1440 e quadro útil de 2304×1440. Recortes em
  `corpo-mage.png`, `corpo-nak.png` e `corpo-grub.png`.
- Carga e memória do corpo: Mage 223 ms e 111 MB; Nak 336 ms e 268 MB; Grub 377 ms e
  262 MB. Nak e Grub somam a luz do casco, uma folha maior que a do corpo.
- Na batalha Grub contra Mage, a opção ligada somou 616 MB, com corpos e tiros.

## Troca de mobile na sala (01/01/2027)

Cada escolha lia a folha completa na thread principal, dentro do desenho, e soltava a
anterior. Medido com Godot 4.7.2 no Linux, Intel UHD 630, janela de 1280×800:

| Pior quadro | Antes | Agora |
| --- | --- | --- |
| Troca de mobile, opção ligada | 274 a 778 ms (6 mobiles) | 15 a 33 ms (16 mobiles) |
| Troca de mobile, opção desligada | 8 a 18 ms | mesmo código |
| Entrada na batalha, já aquecida (antes simulado com as folhas na memória) | 476 a 482 ms | 463 ms |

- Só mover a leitura para outra thread deixava 54 a 144 ms na thread principal, pelo
  envio da textura à GPU. Essa pausa agora ocorre no loading, em um quadro por folha.
- A figura da faixa e a da folha completa diferem no máximo 18 em 255, com média de
  0,07, por causa dos mipmaps. Comparados os 16 mobiles em três instantes do idle.
- As 17 imagens somam 7,8 MB no repositório.
- No caminho do Android, a sala recria o sprite nativo a cada troca para poupar
  memória. Simulado neste computador, custa 45 a 95 ms, e cerca de 470 ms no Bigfoot,
  pela suavização 4×. Não mudou nesta entrega nem foi medido em aparelho.

## Limites

- É uma interpretação nova, não uma versão mais nítida do mesmo desenho.
- Piloto, avatares e retratos da sala continuam pixelados.
- Grub: em poucos quadros com pouca vida, a borda da última faixa mostra um vão estreito.
- Raios e partículas da luz do casco são o original ampliado, sem redesenho.
- Boomer: em dois quadros do uso de item a lâmina sai levemente curva.
- Raon e Lightning: peças que voam no dano podem mudar um pouco de forma entre quadros.
- Nos saltos com fumaça do Armor, a fumaça passa menos sobre o casco que no original.
- O escapamento do Armor fica levemente torto em alguns quadros de dano e do SS.
- As runas do círculo do Mage são uma leitura aproximada: o original não tem
  pixels suficientes para definir cada símbolo.
- O chifre do filhote é sempre branco; no original ele é preto e amarelo ao sair do portal.
- O pescoço do Dragon é desenhado entre duas peças e pode mostrar uma dobra
  escura em poses extremas quando ampliado.
- Android, Windows e Linux não foram testados com a opção ligada. As folhas
  passam de 4096 pixels, limite de alguns aparelhos Android antigos.
- A bateria completa e as partidas ficam para o CI.
