# Escurecimento do cenário no SS

REQ-19/20/44/45. Base do porte `b5a94459`. Correção visual do treino
offline para os dois participantes e os 16 mobiles.

## Plano

1. Seguir a ação `sfire`, a atualização de batalha e a ordem de desenho
   no Ghidra. Conferir na montagem x86 os limites e a cor do retângulo.
2. Reproduzir a ausência do efeito e testar amostras derivadas da montagem.
3. Usar o relógio fixo da partida em BattleArt e compor a sombra em Game.
   Preservar simulação, previsão, RNG, imagens e perfil.
4. Validar disparo, fim do voo, pausa, retomada e reinício com testes
   focais e conferir pixels da cena na GPU.

## Evidência estática

Ghidra 12.2 headless, JDK 25, `.tools/mobile-animation-port/GunBound.gme`
do Thor's Hammer. SHA-256
`4af6283dfd151f5256b9bc0da8d07fff16384950c00da3b2baae825f5fc0fcde`,
igual à cópia de `.tools/gunbound-client`. Endereços VA, x86 LE de 32 bits,
base `0x400000`. O runner `run_ghidra.py` da skill reabriu o projeto
`builds/ghidra-work`. Comandos, manifestos e ASM em `.tools/ss-sky/`,
pastas `action`, `loop`, `layers`, `map` e `armor`. Os cinco pares
`run.json` e `manifest.json` registram sucesso. O primeiro levantamento
(`render`) não reconheceu o slot de resultado. A tabela em `0x5566d8`
confirmou a entrada `0x4c8890`, indicada ao Ghidra em `map`.

| Etapa | Evidência e contrato |
| --- | --- |
| Início | O caso `0xc409` de `0x4b5460` carrega EDI com 1 em `0x4b7a5f`, grava estado 1 e contador 0 em `0x4b7b26/2c` (base em `[0x5b3484]`, offsets `+0x5f3768/6c`) e usa `sfire` em `0x4b7ba5/7bd7`. A string em `0x553b78` é `736669726500`. A ação precede a emissão. |
| Tempo | `0x413130` divide a diferença de timeGetTime por 50 ms. O slot +0x24 chama `0x4bd8b0`. Em `0x4c1a6e..c5` o contador avança depois dos objetos (`0x4be239`). Aos 20 passos o estado 1 passa a 2. |
| Cor | `0x4c3065..312b` pula o desenho no estado 0. No estado 1, triplica o contador, desloca 6 bits, divide por 20 com truncamento e desloca 24 bits. Nos estados 2 e 5 envia `0xc0000000` a `0x4edb50`, preto com alfa 192/255. O retângulo cobre (0,0) a (799,599) com SRCALPHA e INVSRCALPHA. |
| Camadas | Em `0x4134a7..35f2`, os slots +0x2c e +0x30 desenham fundo e terreno (`0x4c1c90`, `0x4e3aa0/3bd0`) e colunas (`0x4c1d10 → 0x4508a0`). Após preparar texturas no +0x34, o +0x38 (`0x4c3020`) desenha o preto antes de RiderTexture e demais atores, tiros e interface. |
| Último objeto | No Armor, `0x44eed2` chama `0x42de70`. O construtor `0x44d970` usa o grupo 100002 e a vtable `0x555ac4`. Em `0x44ef25`, `0x43a530` procura outro objeto ativo desse grupo e marca +0xf3f. Na saída do projétil, `0x44e18b..e20d` ou `0x44e718..e772` marca +0x14 e repete a busca. Sem sucessor, grava estado 5 e contador 0. Também há busca após a última emissão do Bigfoot em `0x48b2b5`. |
| Fim | O passo de saída já incrementa o contador para 1. Na contagem 20, `0x4c1aa4` grava 6 **no contador** e `0x4c1aae` zera **o estado**. A rampa de saída do estado 6 em `0x4c30d7` não é acionada por essa transição. |

## Integração

O porte usa a fase de voo do SS aceito como equivalente local à cadeia
de objetos. Isso inclui preparação, rajadas, filhos e efeitos pendentes.
É uma adaptação para as famílias com etapas secundárias. Não foi medida
a duração individual de cada cadeia no Windows. Um novo tiro reinicia
a apresentação. A sombra cobre o quadro lógico de 1280×800 do porte.

Em `battle_art.gd`, o alfa inteiro vem de `flight_elapsed` em passos de
50 ms. O relógio visual `spark_tick` mantém a contagem após o último
passo de voo. `game.gd` compõe o retângulo antes de Thor e dos mobiles.
`weather_art.gd` e `mage_weather_art.gd` aplicam a luz restante à camada
aditiva da eletricidade, desenhada separadamente pelo Godot. Essa ordem
pode diferir do cliente em pixels já saturados pela soma.

## Validação local

Godot 4.7.2, perfis isolados, uma suíte por vez com `./scripts/check.sh`.

| Suíte | Resultado |
| --- | --- |
| `test_classic_shot_timing` | 256 verificações. Armor local e Bigfoot CPU, bloqueio, preparação, emissões, fim da sombra e T1/T2. |
| `test_classic_shot_timing_scene` | 65 verificações. Pausa, retomada e reinício a 30, 60 e 120 FPS. |
| `test_mage_weather_art` | 41 verificações. Geometria e mistura das colunas. Três avisos de leitura direta de PNG pela suíte na fonte. |

Ghidra avisou sobre certificados do macOS. A primeira execução Godot
no sandbox também acusou erro de certificados. A repetição isolada
fora do sandbox passou sem esse erro.

Captura da cena em OpenGL Compatibility, Apple M4 Pro, 1728×1080 úteis.
Miramo A, seed 42, Armor, 65°, força 88%, vento zerado no modelo e câmera
fixa. O probe local `.tools/ss-sky/probe.gd` avançou 66 quadros de 1/60 s
e depois passos de 50 ms até a saída e a recuperação. Registros
`base.log` e `fixed.log` na mesma pasta. Três leituras durante a pausa
no passo 10 coincidiram byte a byte com o quadro congelado.

| Passo | Alfa esperado | Céu em (600,180) antes | Depois |
| --- | ---: | --- | --- |
| 0 | 0 | #E6D1FE | #E6D1FE |
| 1 | 9 | #E6D1FE | #DEC9F5 |
| 10 | 96 | #E6D1FE | #90829E |
| 19 | 182 | #E6D1FE | #423B48 |
| 20 e 21 | 192 | #E6D1FE | #39333E |
| 49, saída | 192 | #E6D1FE | #39333E |
| 67 | 192 | #E6D1FE | #39333E |
| 68 e 69 | 0 | #E6D1FE | #E6D1FE |

No passo 20, o terreno em (700,739) passou de #F6FAFF a #3D3E3F.
O mobile em (863,627) manteve #EEEEEE e o tiro em (1069,365) manteve
#EE4422. As faixas do HUD de y=0 a 77 e de y=989 a 1079 coincidiram
entre as capturas antes e depois da correção. Aceite visual humano e
matriz de partidas no CI pendentes. Não houve exportação de pacote.
