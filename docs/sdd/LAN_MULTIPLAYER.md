# Multiplayer em rede local

REQ-LAN-1 a REQ-LAN-6, [ADR-180](DECISIONS.md). Pedido do usuário de 29/12/2026:
jogar na mesma LAN de forma simples e automática, sem senha e sem preocupação
com trapaça. O criador da sala é o Administrador e o servidor.

**Estado:** só REQ-LAN-1 está implementado. O restante é proposta em discussão
com o usuário e pode mudar.

| Requisito | Conteúdo | Estado |
| --- | --- | --- |
| REQ-LAN-1 | O modelo da batalha aceita dois times de 1 a 4 pilotos | Implementado no modelo; HUD, sala e loading ainda mostram dois |
| REQ-LAN-2 | Salas abertas na rede aparecem sozinhas no lobby | Proposta |
| REQ-LAN-3 | Só o Administrador muda título, mapa, tipo de jogo e tamanho (1vs1 a 4vs4) | Pedido do usuário; a fazer |
| REQ-LAN-4 | Todos jogam a mesma partida, com a ordem definida pelo Administrador | Pedido do usuário; técnica proposta |
| REQ-LAN-5 | Em rede, trocar de janela avisa e não pausa | Proposta |
| REQ-LAN-6 | Queda de jogador, queda do Administrador e versões diferentes têm resposta clara | Proposta |

## Regras de equipe (REQ-LAN-1)

`MatchConfig.resolve_teams(pilotos, times, ajustes)` cria a partida. `resolve`
continua como a entrada do 1×1 e mantém a ordem dos sorteios.

- **Ordem dos turnos:** a regra de atraso não muda. Em empate, joga o assento
  seguinte ao último que agiu. Por isso os times entram intercalados.
- **Eliminação:** quem cai sai da fila, não regenera e não recebe dano. A partida
  acaba quando resta um time. Quem morre no próprio turno passa a vez.
- **Vencedor:** `winner` é um time. Use `Match.won(assento)`.
- **Ouro:** dano e morte de aliado contam como fogo amigo, na regra que antes
  só valia para o próprio atirador.
- **JEWEL:** os pontos vão para o time do piloto.
- **Team Teleport:** troca de lugar com o aliado de menor energia, como já dizia
  a descrição do item.
- **Movimento:** mobiles a menos de 60 px se bloqueiam, mas podem se afastar.
- **Nascimento:** cada piloto recebe, por sorteio, uma das oito faixas do mapa,
  com os times misturados (confirmado pelo usuário em 29/12/2026). Adaptação declarada. Em Adium Root B, Dummy Slope B
  e Stardust B uma faixa não tem chão, e a busca avança até 80 px.
- **CPU:** mira no adversário vivo mais próximo. Não há tática de equipe.

O 1×1 conserva as regras próprias de bloqueio, nascimento e direção inicial.

## Validação local (29/12/2026)

Container Linux, Godot 4.7.2 sem janela. `test_teams` cobre tamanhos, ordem,
eliminação, ouro, JEWEL, Team Teleport, repetição de um 4vs4 e nascimento nos
22 mapas. Para o 1×1, um roteiro temporário comparou 32 partidas antes e depois
da mudança (16 mobiles, SOLO e JEWEL, comandos sorteados e pouca vida): eventos,
atores, ordem, RNG, ouro e terreno iguais. O roteiro não busca tiros da CPU;
isso fica para as 103 partidas do CI.
