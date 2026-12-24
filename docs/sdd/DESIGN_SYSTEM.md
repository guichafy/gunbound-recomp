# Design system do novo design

Estado: proposta de 24/12/2026, aguardando aprovação do usuário. Nenhum
código foi escrito. REQ e ADR entram com a primeira etapa aprovada.

## Objetivo

Modernizar as telas e utilitários que ainda usam a arte antiga, com um padrão
único e versionado. O padrão vira a skill `gunbound-design-system` e guia todo
o desenvolvimento do novo design. Tudo segue “New Graphics (beta)”
(`Options.new_graphics`), desligado por padrão, conforme
[o contrato da opção](MOBILES_HD_BETA.md).

Fora do escopo: regras da partida, CPU, física, perfil, rede, mapas e avatares.
As telas atuais e seus originais continuam intactos com a opção desligada.

## Situação atual

- A opção cobre só corpo, tiros e explosões dos 16 mobiles.
- Lobby, sala e loja ocupam um palco 800×600 e sobram faixas nas laterais.
- Cores, fontes e estilos são definidos em cada tela. Há cerca de 150 cores
  diferentes nos scripts.
- `ui.gd` usa fontes do sistema, que mudam entre as plataformas.
- Vários textos fazem parte das imagens e não seguem o idioma escolhido.

## Caminhos considerados

| Caminho | Vantagem | Custo |
| --- | --- | --- |
| Tela larga, mesmas funções | Usa a tela toda e melhora o toque | Duas versões de cada tela |
| Mesmo layout com arte nova | Mais rápido | As faixas laterais continuam |

O usuário escolheu a tela larga em 24/12/2026.

## Prévia

![Sala](../design-system/sala-0.1.png)

![Componentes](../design-system/componentes-0.1.png)

As imagens são montagens em 1920×1080, não capturas do jogo. Usam a arte beta
dos mobiles, o mapa e os itens já existentes. Falta o piloto sobre o mobile. O
emblema da patente e a fonte são provisórios. Os ícones de clima e itens são
os atuais.

## Base visual

- **Identidade:** azul do GunBound, contorno escuro, dourado para a ação
  principal, ciano no time A, amarelo no time B. As listras diagonais ficam só
  nas faixas de time e no carregamento.
- **Cores por função:** os 12 nomes da prancha. As telas usam o nome, nunca o
  valor. Texto e fundo têm contraste mínimo de 4,5.
- **Fonte:** Rubik, licença OFL, incluída no jogo com a licença. Tamanhos 28,
  21, 17, 15 e 12. Nomes de avatares em coreano usam a fonte do sistema.
- **Medidas:** espaços 4, 8, 12, 16, 24 e 32; raios 6, 10 e 14; contorno 2.
- **Toque:** controles com área mínima de 44×44 na medida lógica e 48 dp no
  Android, mesmo quando o desenho for menor.
- **Movimento:** 0,12 s em botões e 0,2 s em janelas. Nada atrasa um comando.
- **Desenho:** painéis e controles por código. Imagens geradas só para
  ilustrações e ícones, sem texto dentro delas.

## Componentes da versão 0.1

Botão (principal, comum e perigo), painel, seletor, controle deslizante,
interruptor, campo, lista, cartão, etiqueta, barra, janela, aviso e faixa de
time. Cada um tem os estados normal, foco, pressionado e inativo que se
aplicam a ele. Mouse, teclado e toque acionam o mesmo comando.

## Layout

A base lógica é 1280×720. A tela escala até caber na área segura e distribui o
espaço que sobra, sem faixas vazias. Em 16:10 cresce a altura da linha
principal. Em celulares largos crescem os cartões dos times e o painel de itens.

### Sala

- Topo: voltar, modo, tamanho, piloto e configurações.
- Linha principal: time A, mapa com lado e clima, time B.
- Linha de escolha: mobiles, ficha do escolhido e itens.
- Rodapé: descrição do que está em foco e Iniciar.

Mudanças em relação à sala atual:

1. As vagas vazias saem, porque o treino é 1×1. O cartão de time aceitará mais
   vagas quando houver multiplayer.
2. O custo do item aparece na mesma escala do atraso, por exemplo 80 no Dual.
   Hoje a grade mostra 600 e a dica mostra 80. A regra não muda.
3. Configurações volta a ter botão na sala. Hoje o acesso fica no lobby.
4. As placas fixas “No death” e “Basic” saem por não oferecerem escolha.

## Estrutura e versão

- `assets/design/tokens.json`: fonte única dos valores, com o campo `version`.
- `scripts/design/`: tema, componentes e telas novas.
- `skills/gunbound-design-system/`: regras, exemplos, passo a passo e histórico
  de versões. A skill aponta para os tokens e não copia valores.
- Catálogo: cena de desenvolvimento com todos os componentes e estados.
- `game.gd` escolhe a tela antiga ou nova. As duas usam as mesmas ações e
  dados. Trocar a opção não perde escolhas.

Versão `maior.menor.correção`: correção ajusta valores, menor acrescenta
componente, maior muda ou remove nomes. A versão 1.0 sai quando todas as
etapas estiverem prontas.

Testes: versão igual ao histórico, contraste mínimo, estados completos, área de
toque, cores somente por nome, textos nos dois idiomas, mesmas ações nas duas
salas e retorno exato à sala atual com a opção desligada.

## Etapas

Cada etapa termina com capturas e aprovação do usuário.

1. Base, componentes, catálogo, skill e sala.
2. Lobby, configurações e login.
3. Loja.
4. HUD da batalha, carregamento, resultado e janelas da partida.
5. Ícones de itens, clima e patentes.

O login aparece antes de a conta carregar as preferências. Ele usará a última
escolha feita no computador. Mapas e avatares exigem uma decisão separada.
