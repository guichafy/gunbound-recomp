# Impacto dos 48 tiros em Thor’s Hammer

Base `a89c4f3f`. REQ-04/05/07/08/19/23–26/35–38/44/45/52 e REQ-JEWEL-46.

## Plano e critérios

1. Rastrear no Ghidra os argumentos de emissão dos 16 mobiles, os
   consumidores comuns e as transformações. Fixar PE e DAT por SHA-256.
2. Reproduzir os extremos no centro, testar distâncias, sinais, clima e
   estágios especiais com esperados independentes derivados do cliente.
3. Compartilhar o cálculo do cliente entre voo real e snapshot. Manter a
   ordem de escudo, HP, crédito, JEWEL e efeitos sem ataque direto.
4. Comparar o consumidor com x86, medir novamente os impactos dos 48 tiros
   e executar os modelos e as partidas completas.

## Causa e medida

A antiga rota de dano circular multiplicava a potência pelo raio dividido
pela distância ao centro, com mínimo de um pixel no denominador. Atingir
perto do centro podia multiplicar o dano por dezenas de vezes. Essa regra
também usava outro centro geométrico. A conversão de dano em HP já
limitava a perda à vida restante, o que escondia parte do erro.

Impactos isolados no centro do Bigfoot, sem atributos, itens ou clima.
A tabela mostra o valor informado no evento antes do limite de HP. A
medição usa o primeiro componente de cada tiro na mesma posição.

| Tiro | Base anterior | Após a correção |
|---|---:|---:|
| Nak T1 | 3.000 | 192 |
| Nak T2 | 6.125 | 336 |
| Nak SS | 6.300 | 345 |
| Armor T2, primeira fase | 3.304 | 236 |
| Trico T2 | 1.800 | 150 |
| Ice T1 | 3.630 | 211 |
| Dragon T1 | 4.205 | 290 |

A soma de vários impactos continua possível. Por exemplo, o SS do Mage
contra Lightning no centro removeu 300 de escudo pelo EMP e 311 de HP
pela explosão. O total de 611 nessa condição não representa um golpe
único de 611 contra HP. A correção preserva ambos os eventos.

## Evidência do binário

Ghidra 12.2 headless, JDK 25, linguagem x86 LE 32, base 0x400000.
Endereços abaixo em VA hexadecimal. O PE fornecido foi conferido antes
do uso no Ghidra e no emulador Unicorn 2.1.4.

| Arquivo | SHA-256 |
|---|---|
| GunBound.gme | `4af6283dfd151f5256b9bc0da8d07fff16384950c00da3b2baae825f5fc0fcde` |
| characterdata.dat | `b7278385d6ea60af3cdcbccbf6df15a74e857f196adbb87e5e99bea6a0feecaf` |

- Foram examinados os [16 MainAction](BATTLE_SHOT_MATRIX.md#mainaction-e-chamadores),
  incluindo o corpo do Raon em 49c13f e a chamada em 49c2dc. Os caminhos
  42bbb0 e 42de70 passam os argumentos a 41da80 em 42d667–42d68b e
  42f0c8–42f0e2. ECX contém o tipo nativo. A pilha fornece mundo, objeto,
  arma, divisor e seletor de SS. O quinto argumento prevalece sobre a arma.
- Em 41e4a4–41e4ef, o divisor efetivo tem mínimo 1. O IDIV trunca para
  zero. A potência soma `trunc(3 × Attack / divisor)`. O diâmetro soma
  `trunc(trunc(Dig / 2) / divisor)`. A base do DAT permanece inteira.
  Os três materiais coincidem no arquivo fixado. A máscara de ataque
  corresponde às colunas 54, 67 e 80. O T1 do Aduka usa a máscara 1 e o
  Mage usa 4. Os valores 70 e 100 de outras colunas eram inadequados.
- 450eb0 chama 45db20. O centro inclui a origem do corpo e a inclinação.
  Para o afastamento horizontal, usar `trunc(dx × 100 / aspecto)`. A
  distância euclidiana usa esse valor e dy. O alcance é
  `R = trunc(diâmetro / 2) + 10`. Na borda e além dela o dano é zero.
  Dentro, calcular `f = trunc((R − distância) × 1000 / R)` e depois
  `trunc(potência × f / 1000)`. Seguem o percentual do item, o bônus
  com metade de Force, a vulnerabilidade ajustada por defesa, proteção e
  tipo, e as resistências. Preservar cada truncamento.
- O consumidor compartilhado é [aduka_combat.gd](../../scripts/aduka_combat.gd).
  [shot_impact.gd](../../scripts/shot_impact.gd) prepara os componentes
  das famílias sem inicializador específico. Os dados de material vêm
  de `assets/xfs/jewel/combat.json` e as máscaras de `assets/classic/ice_effects.json`.
  JEWEL conserva seu próprio consumidor. Efeitos circulares sem dados de
  projétil usam queda linear dentro do raio informado.
- Force é um acumulador separado em +15c0. O primeiro contato vale pelo
  menos 20, com teto 100 e um avanço por passo. Armor e Trico amostram
  a varredura em 455cc0. No T2 orbital do Trico a saída do tornado segue
  o X publicado. As famílias sem varredura nativa ainda amostram Force
  na posição inicial de cada passo em voo livre.

## Componentes por mobile

Cada célula contém potência base / diâmetro antes de atributos e efeitos
especiais. A coluna final contém os divisores do bônus em ordem T1, T2,
SS. Uma seta indica uma mudança de fase ou um novo componente. A potência
não é o total que uma salva inteira deve causar.

| Mobile | T1 | T2 | SS | Divisores |
|---|---|---|---|---|
| Mage | 200/66 | 186/54 | EMP e 380/60 | 1, 2, 1 |
| Bigfoot | 86/52 | 70/40 | 92/48 | 4, 6, 8 |
| Nak | 200/60 | 350/70 | 360/70 | 1, 1, 1 |
| Armor | 210/68 | 236/56 → 165/39 | 280/70 → 560/84 | 1, 2, 1 |
| Trico | 200/70 | 150/48 | 8 explosões de 128/60 | 1, 3, 1 |
| Boomer | 254/48 | 118/42 | 350/46 → 700/55 | 1, 4, 1 |
| Raon | 90/54 | mina 200/42 | supermina 400/42 | 3, 2, 1 |
| Lightning | raio 230/40 | raios 230/40 | raio 230/40 | 1, 1, 1 |
| JD | 180/64 | 240/54 e atração | cristal, base 14 por passo | 1, 1, sem explosão |
| ASate | 190/54 | 160/46 | 140/44 | 1, 3, 8 |
| Ice | 220/66 | 310/56 | 350/60 | 1, 1, 1 |
| Turtle | 230/56 | 224/46 | 300/46 → 6 filhos de 210/27 | 1, 2, 1 |
| Grub | 190/50 | 94/38 | 26/36 por passo | 1, 4, 1 |
| Dragon | 290/58 | 200/54 | 5 filhos de 160/54 | 1, 4, 5 |
| Knight | 136/48 | 128/40 | 126/40 | 3, 5, 8 |
| Aduka | 152/64 | guia do Thor | guia do Thor | 1, raio próprio, raio próprio |

## Casos especiais

- Armor T2 em 4688b0 reduz os seis campos a 7/10 após o primeiro contato.
  No SS, 44da30 e 44dcac aplicam os percentuais 200 e 120 ao retomar o
  voo, via 40ada0 e 40a8c0. Mantém-se o relógio de abertura do porte
  (2 s e espera de 0,73 s). O PE compara o contador com 36 em 44d9e5
  e aguarda o fim da ação EPA. A duração completa permanece por validar.
- Trico SS em 4ad230 e 4acd10 inicia a sequência sem atingir diretamente.
  431d90 cria novos objetos e 40ab20 divide os campos já preparados por
  dois. Os filhos começam sem o Force do guia. Reproduzidos os controles
  da [auditoria do Trico](TRICO_DAMAGE_WEATHER_AUDIT.md). No contato fixo
  do T2 contra Raon em (499,479), o dano passou de 2.545 para 85. Com
  Armor restaurado antes de cada consulta, o SS deu 74, 0, 33, 45, 0,
  0, 0 e 0 para cada um dos três níveis de Force do guia (0, 20, 100).
- Raon em 4375f0 e 437870 prepara as minas com divisores 2 e 1.
  A detonação em 497ad0 usa o centro dez pixels acima da mina.
  Mudar a autoria após o plantio preserva a potência preparada.
- O raio do Lightning e a eletricidade anexa que usa 431d90 selecionam
  o SS em 431fa9. Os campos do raio são 230/40 com aspecto 143 antes de
  bônus, inclusive no T1 e T2. A eletricidade anexa divide por dois
  após a soma. O choque e a cadeia mantêm parâmetros próprios.
- JD SS em 490820 cria o cristal. O teste em 48f7da lê a ação EPA +24,
  cujo valor 14 é morte. O tipo fica em +1a2c. Um Knight vivo recebe
  12 por passo com atributos neutros dentro da área. Ver também
  [o controle independente de ação e tipo](ICE_KNIGHT_EPA.md).
- ASate 480310 → 42f4b0 e Knight 47ca40 → 4305c0 inicializam os tiros
  do satélite. O SS do ASate passa divisor 8 mesmo com seis disparos.
  Dragon SS em 46ca60 → 4388e0 emite cinco filhos sem explosão do guia.
  Turtle SS em 432850 → 43307c inicializa cada filho com divisor 1 e
  aplica 70% e 60% depois de Attack e Dig.
- Grub em 471fd0 passa 4 nos dois ramos do T2 (472731 e 4728a4).
  O SS conserva o dano por passo de 488780. Os guias T2 e SS do Aduka
  acionam o Thor, sem potência direta. Preservados os três guias do T2
  escolhidos anteriormente para o treino. O cliente emite dois.

## Reprodução e limites

O [roteiro da auditoria](SHOT_DAMAGE_VALIDATION.md#reproduzir) contém a
preparação local do cliente, as sondas de voo e os argumentos de saída.
Os comandos de reprodução abaixo descrevem o ambiente de validação com
Godot 4.7.2, Unicorn 2.1.4, Pillow e o cliente local fornecido. As matrizes
pesadas ficam reservadas a um executor de CI com esses insumos ou a uma
solicitação explícita de execução local. O workflow padrão executa as
suítes e as partidas. As sondas que dependem do PE são independentes.

```sh
mkdir -p .tools/impact/profile
export HOME="$PWD/.tools/impact/profile"
audit=tests/tools/shot_damage_audit
client=.tools/gunbound-client
godot --headless --path . --script "$audit/impact_probe.gd" -- "$PWD/.tools/impact/final.csv"
python3 "$audit/compare_impacts.py" "$client" .tools/impact/final.csv
python3 "$audit/secondary_blast.py"
./scripts/check.sh test_shot_impacts test_classic_flight_parity test_native_weather_roster
```

O comparador usa o primeiro componente de impacto direto e os divisores
da emissão, com o mesmo deslocamento e Force observado no Godot. Isola
a explosão do Mage SS removendo o custo do EMP. Nas comparações x86, a
inclinação é zero, o contato é controlado e serviços de alocação e
apresentação são substituídos. A sonda de explosões secundárias começa
em 431f9c com o objeto zerado e para em 4322f3 antes da chamada virtual.
Desativa o modificador de dimensão do estágio. Os testes com minas,
filhos, raios e cristais exercitam cada produtor separadamente.

Os resultados não certificam a partida inteira no Windows. Persistem as
adaptações de origem do ator, colisões especiais, tempo do Armor SS,
ativação de itens e anexos de clima em famílias que ainda usam a rota
offline. O voo real e a previsão podem coincidir entre si e mesmo assim
ter um contato diferente do cliente. A análise cobre dano de impacto,
sem mudar a escala de potência da barra de lançamento.

## Resultados locais em 18/12/2026

| Ensaio | Resultado | Alcance |
|---|---|---|
| Ghidra | 4 exportações validadas, 86 endereços solicitados | Chamadores, ASM, dados e consumidores. O primeiro lote incompleto de efeitos foi refeito com as entradas confirmadas. |
| Consumidor isolado | 79.872 casos sem divergência de dano, HP ou escudo | Mesmos operandos nas duas implementações, com divisor controlado no inicializador. |
| Impactos no Godot | 172.032 amostras distintas | 48 armas × 16 alvos × oito condições, com variações de atributos e distância. |
| Comparação direta com x86 | 53.248 amostras, zero diferenças | 32 armas com componente direto × 16 alvos × neutro e Force × 52 condições. Inclui o primeiro impacto do Armor T2, antes da transformação ou divisão dos SS. |
| Explosões secundárias | 20 controles x86 | Trico e Lightning, com Attack e Dig de 0, 3, 50 e −3. |
| test_shot_impacts | 153 verificações aprovadas | Inclui minas após transferência, satélites, transformação, multiplicidade, Force e guias. |
| Voo e previsão | 6.144 cenários, 43.776 verificações aprovadas | As 48 armas contra todos os alvos nas oito condições. |
| Voo dirigido e calendário | 1.154 cenários, 12.378 verificações aprovadas | Inclui 792 turnos do calendário. |
| Mapas e itens | 1.302 cenários, 10.576 verificações aprovadas | 22 lados e 1.280 casos com itens. |
| Lançamento | 423.417 verificações aprovadas | Grade de velocidade, direção e potência. |

No recorte de centro neutro, a triagem de valores publicados acima de 600
passou de 278 em 768 para 1 em 768. O ensaio chama o impacto diretamente,
inclusive para guias. Esses totais não medem a frequência de acertos em
partidas. No voo com todos os alvos, o T2 do Trico sob Tornado contra Raon
somou 91 em dois eventos, o maior de 74. O SS sob Force contra Armor
somou 99 em dois eventos, o maior de 63. São trajetórias do modelo com
terreno e alvos mutáveis, distintas dos contatos fixos acima.

A bateria local foi interrompida a pedido do usuário após 32 partidas
concluídas de 103. Os dois grupos foram encerrados, inclusive os
processos Godot filhos. Os 281 testes Python passaram. Duas expectativas
anteriores precisaram de revisão. Em `test_classic_flight_parity`, o
raio do filho do Turtle passou a 13,5 e as 78 verificações passaram na
reexecução. Em `test_native_weather_roster`, o inventário passou a incluir
Armor e Trico. A atualização foi verificada estaticamente. A reexecução
dessa suíte e a validação completa ficam pendentes no GitHub Actions.

## CI do PR 81

Na execução [50234085662](https://github.com/guichafy/gunbound-recomp/actions/runs/50234085662)
do commit `b8c2f4f7`, somente a partida JEWEL 21 excedeu 900 s em ambos
os desktops. O catálogo usa o índice 12 para o caso 21, Miramo Town B,
Bigfoot contra Mage, seed 4621. Os artefatos de qualidade registraram
apenas TIMEOUT para a partida, sem o placar ou o último turno.

Plano de correção de REQ-32 e REQ-JEWEL-46

1. Reproduzir a decisão da CPU com seis joias negativas e uma vaga bloqueada.
2. Testar a prioridade de reposição, a penalidade real e a preservação do
   plano normal com joia positiva ou vaga livre.
3. Manter seed, pontuação, limite de 900 s e as 103 partidas no CI.
   Registrar o andamento para distinguir um impasse de um turno caro.

Os dois relatórios registraram 102 partidas concluídas e código 124 na
partida 21. A suíte de clima atualizada e as 153 verificações de impacto
passaram nos dois sistemas. A seed 4621 pode fornecer seis penalidades
já entre os 15 primeiros pares de sorteios. A efetiva presença simultânea
das seis depende de terreno, contatos e quedas. Os logs anteriores não
demonstram que esse foi o estado no instante do timeout.

O teste controlado coloca seis joias de −5 com placar 45 × 30. O planejador
antigo mirava no piloto imune e rejeitava o tiro que reabria uma vaga.
Duas verificações falharam antes da correção. Com o ajuste, o Mage T1
a 30° e potência 25 libera uma vaga, o placar passa a 40 × 30 e o
sorteio avança no turno seguinte. Cinco joias estabelecidas ou uma joia
positiva, inclusive em queda, preservam a estratégia anterior.
`test_jewel_integration` passou em 274 verificações. O CI recebe a
partida completa sem trocar o cenário nem conceder pontos. Os logs
registram a primeira ocorrência de bloqueio e o progresso a cada 25 tiros.
