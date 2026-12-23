# Novos gráficos em beta — REQ-HD-BETA / ADR-HD-BETA

## Contrato

Configurações do lobby e da sala ganham “New Graphics (beta)”, em português
“Novos gráficos (beta)”. A opção (`Options.new_graphics`) vem desligada e é
salva com as demais. Ela é a chave única dos novos gráficos do jogo: cada
redesenho futuro (mobiles, tiros, cenário, interface) deve segui-la, sem
criar outra opção. O que não tem arte nova continua com a atual.

Hoje ela cobre o corpo, os tiros e as explosões de Dragon e Bigfoot.
Ligada, `ClassicSprite.set_beta` troca a textura do corpo, a densidade e o
filtro. Desligada, devolve os mesmos recursos que estavam em uso.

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

Toda a arte é do GPT Images (nove imagens, em `source/`). O montador está em
`source/tools/tiros/`.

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

Explosões dos dois: seis fases por explosão. Nos quadros entre elas, uma fase se
deforma na outra. A silhueta, a opacidade e a cor de base seguem cada quadro nativo.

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
- Memória de vídeo: cerca de 277 MB a mais com a opção ligada no desktop.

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

## Limites

- É uma interpretação nova, não uma versão mais nítida do mesmo desenho.
- Piloto, avatares e os outros 14 mobiles continuam pixelados.
- O chifre do filhote é sempre branco; no original ele é preto e amarelo ao sair do portal.
- O pescoço do Dragon é desenhado entre duas peças e pode mostrar uma dobra
  escura em poses extremas quando ampliado.
- Android, Windows e Linux não foram testados com a opção ligada. As folhas
  passam de 4096 pixels, limite de alguns aparelhos Android antigos.
- A bateria completa e as partidas ficam para o CI.
