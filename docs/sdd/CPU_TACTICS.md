# CPU que anda e usa itens — REQ-08 / ADR-168 (20/12/2026)

Refinamento da REQ-08 no treino offline 1×1. Substitui o limite da ADR-008
("sem se deslocar") e o "CPU sem itens" da ADR-058/ITEMS_0_13.

## Natureza da mudança

**Adaptação declarada.** O cliente Thor's Hammer não tem CPU: não há rotina
nativa para comparar. Nada aqui alega paridade. A CPU usa exatamente os
mesmos caminhos do piloto (`TurnActions` com sessão/turno/sequência,
`Match.move_actor`, `Match.use_item`, orçamento `movement_left`, uma
utilização de item por turno, trava de SS por item, Ignorância).

## Fluxo de um turno da CPU (`cpu_turn.gd` + `cpu_tactics.gd`)

1. Primeiro quadro do turno: se a energia está em até 50% do máximo, usa o
   Energy Up que mais cura sem desperdício (`heal_slot`).
2. Busca de movimento no WorkerThreadPool (`begin_move` → `search_move` →
   `finish_move`), em paralelo à espera `TURN_WAIT`. `begin_move` simula a
   caminhada em cópias (`FlightSnapshot`) para metade e todo o orçamento em
   cada lado, descartando pontos com queda, a menos de 18 px do vazio ou
   repetidos. Cada ponto é pontuado com a grade grossa do S1 (10° × 8 de
   força) pela mesma `CpuPlanner.score`. Se o ponto atual já pontua até
   40 px, a busca para ali. Só anda se ganhar ao menos 30 px, com custo de
   12 px pelo orçamento inteiro.
3. Caminha quadro a quadro por `TurnActions.move` até o ponto (ou até o
   bloqueio/fim do orçamento). O relógio do turno corre como para o piloto.
4. Mira normal (`CpuPlanner`) a partir do ponto final, sem mudanças na ordem
   de sorteios.
5. Se a mira escolhida prevê acerto no oponente (`score ≤ 0`, ou seja, o tiro
   toca o mobile) e a arma não é SS, usa um item de tiro: Dual, Dual+,
   Power Up, Thunder e Blood (este só acima de 60% de energia).

A busca de movimento e as decisões de item **não sorteiam** do RNG da partida;
o plano de mira mantém a ordem de sorteios da ADR-053. O estado que ela vê
muda (posição, item usado → SS travado), então partidas com a CPU tática
divergem das antigas — por isso `choose_cpu_shot` continua sem táticas e as
103 partidas de regressão permanecem idênticas.

## Suposições (marcadas para revisão do usuário)

- **S1.** A CPU leva o loadout padrão da sala (`Items.DEFAULT_LOADOUT`: Dual,
  Teleport, Power Up, Energy Up 1). Antes ela não tinha inventário.
- **S2.** Teleport, Team Teleport, Change Wind e Bunge Shot não são usados
  pela CPU nesta entrega (exigem avaliação própria de destino/vento).
- **S3.** Substituída pela ADR-179: Leve não usa itens, considera só metade do
  orçamento e exige ganho de 30 px para andar. Precisa erra 5×, 3× e 1,75× mais
  nos três primeiros turnos próprios. Normal não muda.
- **S4.** No JEWEL a CPU continua parada (a busca de joias já tem regras
  próprias); itens de cura e de tiro funcionam nos dois modos.
- **S5.** Limiares (50% de energia, 40/30/12 px, 18 px de borda) são
  escolhas de jogabilidade, não números do cliente.

## Validação

- Nova suíte `test_cpu_tactics` (41 checks): escolha de cura/item, Ignorância,
  um item por turno, SS sem item, itens não usados, local nunca decide pela
  CPU, RNG e estado vivo intactos na amostragem, orçamento, sessão obsoleta,
  JEWEL parado, cenário Miramo seed 85 em que a CPU anda ~90 px e passa de
  ~104 px de erro para acerto, e uma partida completa repetida com resultado
  idêntico.
- Locais (Linux, Godot 4.7.2): test_cpu_tactics 41/0, test_items 49/0,
  test_items_scene 49/0, test_turn_actions 12/0, test_performance 24/0,
  test_match_sessions 55/0, test_scene 27/0.
- Pendente no CI: bateria completa e as 103 partidas. Pendente humano: ver a
  CPU andar e usar itens na tela.

## Emenda 0.27.1 — comportamento visível (20/12/2026)

Teste do usuário na v0.27.0: "em partida a CPU não se movimentou e não usou
itens". A lógica rodava, mas raramente: em medição com o fluxo da cena
(seeds 11–13, Miramo) a CPU andava em ~1 de 10 turnos, o item de tiro exigia
impacto a ≤ 20 px do centro do alvo e a cura só valia até 50%. Além disso, o
item da CPU não aparecia em lugar nenhum além da pose UsingItem.

- Todos os pontos alcançáveis são pontuados a cada turno (sem a parada em
  40 px); anda com ganho ≥ 3 px e custo de 2 px pelo orçamento inteiro
  (S5 revisada). Medido: 11 de 26 turnos com caminhada.
- Item de tiro quando a mira prevista toca o mobile oponente (`hit` no plano),
  não só perto do centro.
- Cura até 70% da energia, sem desperdício.
- A cena mostra o nome do item usado pela CPU (e o ganho de energia) acima do
  mobile, pois ela não tem barra de itens na tela. Adaptação de apresentação.
- `test_cpu_tactics` (45 checks) exige caminhada e itens numa partida comum.

## Mira pelo dano, por dificuldade — ADR-189 (01/01/2027)

O usuário pediu que a CPU melhore conforme a dificuldade, porque ela perdia 20% do
dano fora da faixa clara da mira. Continua sendo **adaptação declarada**.

| Nível | Escolha do tiro | Escolha do lugar |
| --- | --- | --- |
| Leve | Impacto mais perto do alvo | Impacto mais perto do alvo |
| Normal | Maior dano previsto | Impacto mais perto do alvo |
| Precisa | Maior dano previsto | Maior dano previsto |

- O dano previsto é a vida e o escudo que o voo simulado tira do adversário, menos
  a perda da própria CPU. Ele já inclui a faixa da mira, então a CPU a procura
  quando compensa. Sem tiro que cause dano, vale a distância.
- `CpuTactics` liga o critério (`by_damage`). `choose_cpu_shot`, os sorteios, os
  erros de mira e a escolha da arma não mudam. O JEWEL mantém a pontuação própria.
- O item de tiro continua exigindo que a mira prevista toque o mobile.

### Medidas

Arena Miramo A contra o Mage, com os erros de mira de cada nível e sem os primeiros
tiros imprecisos da Precisa. Dano por tiro e parte dos tiros na faixa de 100%.

| Critério, 8 mobiles com faixa parcial (144 tiros por nível) | Normal | Precisa |
| --- | --- | --- |
| Mais perto do alvo, como antes | 90,0 (38%) | 149,7 (42%) |
| Preferir a faixa clara | 85,2 (65%) | 152,2 (77%) |
| Maior dano previsto | 97,9 (77%) | 171,4 (83%) |

| Turno completo, 16 mobiles (256 tiros por nível) | Normal | Precisa |
| --- | --- | --- |
| Antes | 79,6 | 115,6 |
| Mirar pelo dano | 81,7 | 148,3 |
| Mirar e andar pelo dano | 93,6 | 149,7 |

Uma segunda amostra de 256 tiros comparou só a caminhada: 80,0 contra 90,2 no
Normal e 136,7 contra 146,0 na Precisa. Andar pelo dano ficou só na Precisa para
separar os níveis. São amostras pequenas em um mapa: indicam a direção, não o
equilíbrio de partidas inteiras.
