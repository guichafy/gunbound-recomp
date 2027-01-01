# Design system dos novos gráficos — REQ-DS-1 a REQ-DS-6

Versão 1.1.0, 24/12/2026. Vale só com “New Graphics (beta)”
(`Options.new_graphics`) ligada. A opção vem desligada. O corpo, os tiros e as
explosões dos mobiles têm contrato próprio em
[MOBILES_HD_BETA.md](MOBILES_HD_BETA.md).

## Regra principal

A tela nova é a mesma tela. Composição, posições, textos e tempos ficam como
estão; só a arte é refeita em alta definição. O usuário definiu isso em
24/12/2026, depois de recusar a prévia de uma sala em outro formato e aprovar
o design system.

| Situação | O que fazer |
| --- | --- |
| A tela já tem imagem do cliente | Refazer a imagem na mesma silhueta e no mesmo tamanho lógico |
| A janela é desenhada por código | Usar os componentes do design system, sem mudar a função dela |
| A imagem é só reserva ou não é desenhada | Manter a original e registrar o motivo no teste de cobertura |

## O que mudou

| Área | Arte nova |
| --- | --- |
| Lobby, sala, loja, loading e resultado | Fundos, painéis, botões, ícones, números, cartas e retratos |
| Configurações e janelas auxiliares | Imagens do cliente ou componentes, conforme a origem |
| HUD, itens, clima, Thor, Jewel e patentes | Todas as folhas que a partida desenha |
| Mapas | Fundo, chão e partículas dos 11 mundos em 2× |
| Avatares | 550 itens com peça HD e retrato, com o balanço medido no original |

O pôster do login e o fundo próprio do menu já eram arte de alta definição e
ficam iguais. Os enfeites de mapa continuam desligados (REQ-MAPS-45).

![Telas antes e depois](../design-system/telas-antes-depois.jpg)

![Partida antes e depois](../design-system/partida-antes-depois.jpg)

![Mapas antes e depois](../design-system/mapas-antes-depois.jpg)

## Tela inteira

Lobby, sala, loading e loja mostram o cenário até a borda da janela, até 20:9
(ADR-175). As tiras ficam em `assets/hd/beta/art/cenario` e
`scripts/design/scenery.gd` as desenha. Além de 20:9, a última coluna se repete.
A batalha mantém o quadro 16:10; em monitor 16:9 ela tem faixas pretas laterais.

![Ajustes: antes à esquerda, depois à direita; barra da batalha antes e depois; lobby em 20:9](../design-system/ajustes-antes-depois.jpg)

## Como funciona

- `assets/hd/beta/art.json` liga cada PNG original ao arquivo novo, com
  tamanho, escala e SHA-256 da original.
- `Art` (`scripts/design/art.gd`) devolve a textura nova com o tamanho lógico da
  original. Quem desenha não muda contas, recortes nem posições. Arquivo
  ausente ou divergente mantém a original.
- As texturas novas saem da memória quando ninguém as usa. No celular, folhas
  grandes usam metade da densidade (ADR-174).
- `Game.sync_art` aplica a troca no lobby e na sala. Durante a partida, a arte
  com que ela começou continua até o fim.
- A colisão lê sempre o mapa original. O chão novo é só desenho e recebe as
  mesmas crateras.
- `assets/hd/avatars/xfs/motion.json` guarda, por quadro, a transformação que
  leva a peça ao quadro de referência, medida na animação do cliente. Assim a
  peça HD balança no mesmo ritmo. Em `orbits` ficam as peças de corpos soltos,
  cada um com o próprio recorte e a própria trilha.

## Base visual

- `assets/design/tokens.json` é a fonte única de cores, fonte, espaços, raios,
  área de toque e tempos. O código usa o nome, nunca o valor.
- A fonte é Rubik, com licença OFL em `assets/licenses/RUBIK_OFL.txt`. Nomes em
  coreano usam a fonte do sistema.
- Texto e fundo têm contraste mínimo de 4,5 nos pares declarados.
- `scripts/design/kit.gd` traz botão, painel, seletor, controle deslizante,
  interruptor, campo, lista, cartão, etiqueta, barra, janela, aviso, dica e faixa.

![Componentes](../design-system/componentes-1.0.png)

## Como a arte é feita

1. O recorte original é ampliado e enviado ao GPT Images com o pedido de
   melhorar no lugar, sem mudar forma, posição ou texto.
2. O resultado é alinhado ao original, recebe a cor dele e volta à
   transparência original. Dígitos vêm da ampliação, porque a geração troca
   números. Botões, placas, setas e barras são desenhados por `interface.py`, com
   medidas e cores do original (ADR-176).
3. As folhas geradas e seus pedidos ficam em `assets/design/source/folhas`; as
   ferramentas, em `assets/design/source/tools`. Nada disso vai no pacote.

O passo a passo está na skill `gunbound-design-system`.

## Olhos dos avatares

Em 27/12/2026, a [folha de correções](../../assets/hd/avatars/xfs/eyes.png)
passou a fornecer 33 recortes ao catálogo XFS HD (ADR-177).

| Uso | IDs de cabeça no catálogo XFS |
| --- | --- |
| Equipado, masculino | 71 Great Devil Head, 72 Frankenstein, 74 Angel of Death e 76 Scarecrow Boy |
| Retrato, masculino | 10–19, 25, 30, 31, 37–48, 50 e 51 |
| Retrato, feminino | 0 e 37 |

As [instruções de edição](../../assets/hd/avatars/xfs/source/eyes_prompt.txt)
identificam os dois lotes do ImageGen. Foram aproveitados só os detalhes
dos olhos e da região ao redor, incluindo o focinho nos dois Wolf Hair.
Os retratos masculinos com o mesmo olhar usam as pupilas do Motor Helmet
ajustadas às pálpebras de cada desenho. Os mestres anteriores continuam nas
folhas originais. A nova folha tem 6 × 6 células de 224 px. O campo `cell`
mantém a posição no lote de origem e `region` dá o recorte usado pelo jogo.
O brilho do chifre do Great Devil Head acompanha o novo recorte da cabeça.

Os 33 recortes conservam as dimensões e todos os valores de alfa. O teste
`test_hd_avatar_eyes` confere a cor em áreas dos olhos de oito exemplos.

Na revisão com GPU do pacote local macOS 0.29.2, os olhos ficaram visíveis
e alinhados nos [29 retratos](../design-system/olhos-retratos.png). Seis
páginas da loja cobriram 28 peças. O retrato feminino padrão aparece no
inventário. Nos [quatro pilotos](../design-system/olhos-pilotos.png), cada
linha mostra uma cabeça na ordem da tabela. As colunas mostram a prévia na
loja, a sala, o carregamento e o início da batalha com Bigfoot em Miramo Town A.
O teste também conferiu o retorno ao modo clássico na sala. As 24 capturas
usaram perfil isolado e janela de 1920 × 1080. A batalha e a sala clássica
mantiveram a área de 1728 × 1080 (ADR-175).

## Versão

`maior.menor.correção` em `tokens.json`. Correção ajusta valores, menor
acrescenta componente, maior muda ou remove nomes.

| Versão | Data | Mudança |
| --- | --- | --- |
| 1.1.0 | 24/12/2026 | Dica fora da barra, cenário em tela inteira e peças retas em vetor |
| 1.0.0 | 24/12/2026 | Tokens, 13 componentes e arte nova de todas as telas |

## Validação e limites

`test_new_graphics` confere a troca, os tamanhos, a colisão, os avatares e o
retorno à sala original. `test_new_graphics_assets` falha se uma imagem ativa
ficar sem versão nova. A troca também é testada em 16:9, 20:9 e 16:10, com cantos
transparentes e a dica acima da barra. O smoke dos pacotes liga a opção em lobby, sala, loja e
partida no macOS, no Windows e no emulador Android do CI. Os resultados estão no [HANDOFF](HANDOFF.md).

- Os originais ocupam memória junto com a arte nova em algumas telas. No
  computador, a opção soma cerca de 300 MB de textura no lobby e 700 MB na partida.
- Android físico e Linux com a opção ligada não foram verificados.
- O movimento dos avatares é por peça inteira. Dobras de tecido dentro da peça
  não são reproduzidas.
