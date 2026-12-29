# Multiplayer em rede local

REQ-LAN-1 a REQ-LAN-6, [ADR-180](DECISIONS.md). Pedido do usuário de 29/12/2026:
jogar na mesma LAN de forma simples e automática, sem senha e sem preocupação
com trapaça. O criador da sala é o Administrador e o servidor.

**Estado:** as regras de equipe (REQ-LAN-1) e a sala em rede (REQ-LAN-2, 3 e
parte da 6) estão implementadas. A batalha em rede ainda não: START fica
desligado e explica o motivo.

| Requisito | Conteúdo | Estado |
| --- | --- | --- |
| REQ-LAN-1 | O modelo da batalha aceita dois times de 1 a 4 pilotos | Implementado no modelo; HUD e loading ainda mostram dois |
| REQ-LAN-2 | Salas abertas na rede aparecem sozinhas no lobby; Go To aceita o endereço | Implementado (macOS e Windows) |
| REQ-LAN-3 | Só o Administrador muda título, mapa, tipo de jogo e tamanho (1vs1 a 4vs4) | Implementado |
| REQ-LAN-4 | Todos jogam a mesma partida, com a ordem definida pelo Administrador | A fazer |
| REQ-LAN-5 | Em rede, trocar de janela avisa e não pausa | A fazer |
| REQ-LAN-6 | Queda de jogador, queda do Administrador e versões diferentes têm resposta clara | Implementado na sala; falta na batalha |

O usuário aprovou a proposta em 29/12/2026. A partida só começa com todas as
vagas ocupadas por pessoas prontas; a CPU não completa times.

## Sala em rede (REQ-LAN-2, 3 e 6)

- **Create** pergunta entre sala em rede e treino contra CPU. No Android abre
  direto o treino.
- **Descoberta:** o lobby pergunta por UDP a cada segundo (portas 27910 a 27913)
  e o computador do Administrador responde. Uma sala que para de responder some
  em 3,5 s. A busca usa o broadcast geral e o de cada interface, supondo /24.
- **Entrada:** ENet nas portas 27930 a 27933. O Administrador aplica os pedidos e
  devolve a sala inteira. Ele é o único com a versão final do estado.
- **Regras** em `scripts/net/room_state.gd`: entra no time com menos gente;
  mudar mapa, tipo, tamanho, time, mobile ou itens desfaz o Ready; a sala não
  encolhe abaixo do número de ocupantes.
- **Versão diferente:** a sala aparece marcada e não aceita entrada.
- **Quedas:** sair avisa na hora. Uma queda silenciosa leva até uns 17 s para ser
  notada, folga para quem está carregando ou arrastando a janela. Se o
  Administrador sai, todos voltam ao lobby com a explicação.
- **Permissões:** a tela avisa que o sistema pode pedir acesso à rede local. O
  pacote macOS declara o motivo em `NSLocalNetworkUsageDescription`.
- **Dados recebidos** passam por tamanho máximo e limpeza de texto, mapa, mobile
  e itens. Não há proteção contra trapaça.

Limites: redes que isolam aparelhos (Wi-Fi de visitantes) impedem até o Go To;
atributos dos avatares ainda não seguem com o piloto.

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

Sala em rede: `test_lan_room` cobre regras, busca e conexão; `test_lan_scene`,
as telas. Um roteiro temporário abriu quatro jogos, cada um em um computador
virtual da mesma rede: dois acharam a sala por broadcast e um entrou por Go To;
título, mapa, times e Ready chegaram a todos; um jogo encerrado à força saiu da
sala em 17 s; a saída do Administrador devolveu os outros ao lobby. Não houve
teste em macOS, Windows ou Wi-Fi reais, nem com o firewall deles.
