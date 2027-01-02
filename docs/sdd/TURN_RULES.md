# Dano, escudo, vida e itens por rodada — REQ-TURN-1 a 4

O usuário pediu que ataque e defesa durante a partida sigam o cliente, com os
efeitos de cada rodada, sem perder o equilíbrio. Ele aprovou em 01/01/2027 as
quatro mudanças abaixo, com o escudo travado em zero. Decisão na
[ADR-186](DECISIONS.md).

## Regras

| Requisito | Antes | Agora, como no cliente | Fonte no PE |
| --- | --- | --- | --- |
| REQ-TURN-1, escudo | Regenerava no turno de todos, em porcentagem. O teto subia com a vida perdida. | Regenera só no turno do próprio mobile, em pontos: base do DAT mais Regeneração. O teto é o escudo máximo. O EMP zera o escudo e suspende quatro regenerações do alvo. | `439e40`, `48d8e0` |
| REQ-TURN-2, vida | Trico, Boomer, Ice e Turtle ganhavam 10 por turno. | Nenhum mobile ganha vida por turno. Lua, Proteção e itens continuam curando. | `439e40` |
| REQ-TURN-3, mira | Dano igual em toda a mira. | 100% na faixa clara e 80% fora dela, para jogador e CPU. | `45ec30`, `45f840` |
| REQ-TURN-4, itens e Vida | Ver a tabela seguinte. | Valores do cliente. | `4cc5c0`, `45f840`, `42d6aa`, `41c360` |

| Item ou atributo | Antes | Agora |
| --- | --- | --- |
| Power Up | +30% de dano | +20% |
| Blood | +33% de dano, custo de 8% da vida | +20%, mesmo custo |
| Energy Up 1 | 12%, orgânicos 15% | 15%, orgânicos 20% |
| Energy Up 2 | 30%, orgânicos 33% | 25%, orgânicos 30% |
| Bunge Shot | +25% só na cratera | +25% na cratera e no alcance do dano |
| Vida | +1% por ponto | +10 de vida por ponto |

Orgânicos são Trico, Boomer, Ice, Turtle, Grub e Dragon. Os dois últimos
faltavam no porte.

## Faixa de mira

Ângulos locais. Nos demais mobiles e armas a faixa clara ocupa a mira inteira.

| Mobile | Armas | Faixa de 100% |
| --- | --- | --- |
| Bigfoot, Lightning | T1, T2 | 23–35 |
| Nak | T1, T2 | 15–45 |
| Armor | T1, T2 | 25–40 |
| Trico | T1, T2 | 20–40 |
| Boomer | T1, T2, SS | 35–65 |
| Ice | T1, T2 | 30–60 |
| Grub | T1, T2 | 35–55 |

- A faixa é decidida uma vez por disparo, pela arma selecionada. O segundo tiro
  do Dual+ e os projéteis filhos usam a mesma decisão (byte `651c` do atirador).
- O item soma sobre a faixa: 120% dentro e 96% fora.
- Raios e eletricidade (`431d90`) herdam a porcentagem. Thor (`432320`) usa
  sempre 100%.
- A mira de Bigfoot e Nak em T1 e T2 mostrava um verde só. Agora a parte de 80%
  aparece com metade da opacidade, como nos outros mobiles.
- As folhas do JD pintam de 10 a 40, mas o alcance é de 15 a 55. O HUD desenha a
  mesma folha duas vezes, girada, e cobre o alcance nos dois modos gráficos. As
  outras 45 folhas já batiam com o catálogo. Nenhuma imagem mudou.

## Diferenças declaradas

- **Escudo nunca fica negativo.** No cliente, Regeneração negativa leva o escudo
  abaixo de zero. O usuário escolheu travar em zero.
- **Bunge em raio, eletricidade anexa e mina** continua ampliando só a cratera,
  como já era. O cliente ignora o item nesses três casos.
- **Cura limitada à vida máxima**, regra mantida.

## Bônus de 15% na explosão: existe no código, mas nada o liga

O sinal `5b818` do mundo soma 15% às dimensões da explosão em seis rotinas
(`42d7d5`, `42f0ec`, `42fef1`, `4310e3`, `431fbb`, `438f33`). Todas as
referências a esse endereço no desmonte do PE foram conferidas.

| Onde | O que grava |
| --- | --- |
| Construtor `416349`, início da partida `4bc678` e reinício do turno `43cf9e` | Sempre falso |
| Tiro recebido pela rede, `4b5f0e`, `4b78f2` e `4b7b6d` | Verdadeiro só se o byte após o vento for 1 |
| Tiro enviado, `460bcf`, `461282` e `4bb49a` | O byte é sempre 0 |

Os três envios montam as mensagens `8403`, `c400` e `c409`. Portanto, entre
clientes originais o bônus nunca acontece. O servidor de referência não trata essas
mensagens. Nenhum item, mapa, clima, HUD ou efeito lê ou liga o sinal. O jogo já se
comporta como o cliente, e a [ADR-189](DECISIONS.md) mantém o bônus fora.

Limite: a conclusão vale para este PE. Um servidor comercial poderia enviar o byte
1, mas não há registro disso nas fontes do projeto.

## Bônus do atirador e proteção do alvo: existem no código, mas nada os liga

São dois sinais do mobile, vizinhos dos sinais de item.

| Sinal | Efeito se estivesse ligado | Onde é lido |
| --- | --- | --- |
| `bfd3`, atirador | +25% de dano: 125% na faixa clara e 100% fora dela | `45f840` e as quatro cópias do Knight: `47c358`, `47c9ad`, `47fe51`, `4801fc` |
| `bfd6`, alvo | −20% de vulnerabilidade ao dano comum | `45db20`, em `45e54a` |

- Os dois nascem desligados em `458b80`, quando o mobile é criado.
- A busca pelos bytes dos dois endereços no PE inteiro só acha essa criação e as
  leituras. O uso de itens (`4cc5c0`), a limpeza do turno (`43a8d5`) e a cópia de
  estado (`4209f5`, `463d1c`, `4d1115`) param em `bfd0`, o sinal anterior.
- Em `54878e` os bytes de `bfd6` aparecem por acaso, dentro de uma constante
  matemática.
- As 17 criações de mobile reservam `d1d4` bytes, e nenhuma cópia em bloco usa esse
  tamanho.

O bônus soma com Power Up e Blood: com um deles seria 145% na faixa clara e 116% fora.
O porte já trata a proteção (`native_protection`) e também nunca a liga. O `bfd3`
continua sem porte. O jogo já se comporta como o cliente.

Limite: análise deste PE. O motivo de os sinais existirem é desconhecido.

## Prova

[O oráculo](../../tests/tools/turn_rules_oracle/generate.py) executa as funções do
PE fixado e grava [a fixture](../../tests/fixtures/turn_rules_native.json). Nenhum
valor esperado vem do porte. PE SHA-256 `4af6283d…fcde`, DAT `b7278385…ecaf`.
[test_turn_rules](../../tests/test_turn_rules.gd) compara os 16 mobiles. Antes da
mudança, 203 das 392 verificações falhavam.

A pausa do escudo entra na confirmação da partida em rede. Ela e a faixa de mira
entram no reparo. Por isso o protocolo passou a 5 e todos precisam atualizar.
