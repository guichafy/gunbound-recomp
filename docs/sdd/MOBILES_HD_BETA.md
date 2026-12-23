# Novos gráficos em beta — REQ-HD-BETA / ADR-HD-BETA

## Contrato

Configurações do lobby e da sala ganham “New Graphics (beta)”, em português
“Novos gráficos (beta)”. A opção (`Options.new_graphics`) vem desligada e é
salva com as demais. Ela é a chave única dos novos gráficos do jogo: cada
redesenho futuro (mobiles, tiros, cenário, interface) deve segui-la, sem
criar outra opção. O que não tem arte nova continua com a atual.

Hoje ela cobre o corpo de Dragon e Bigfoot. Ligada, `ClassicSprite.set_beta`
troca a textura do corpo, a densidade e o filtro. Desligada, devolve os mesmos recursos que estavam em uso.

`MobileLooks` declara a pasta em `beta`. `mobile_beta_art.gd` valida
catálogo, hash do `frames.json`, grade e tamanho. Qualquer divergência
mantém o original daquele mobile.

Nesta etapa não mudam: poses, tempos EPA, pivôs, contato, piloto, avatares, tiros,
explosões, retratos da sala, física, dano e CPU. A regra não lê a apresentação.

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

## Limites

- É uma interpretação nova, não uma versão mais nítida do mesmo desenho.
- Piloto, avatares, tiros e os outros 14 mobiles continuam pixelados.
- O pescoço do Dragon é desenhado entre duas peças e pode mostrar uma dobra
  escura em poses extremas quando ampliado.
- Android, Windows e Linux não foram testados com a opção ligada. As folhas
  passam de 4096 pixels, limite de alguns aparelhos Android antigos.
- A bateria completa e as partidas ficam para o CI.
