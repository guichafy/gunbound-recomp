# Multiplayer em rede local

REQ-LAN-1 a REQ-LAN-6, [ADR-180](DECISIONS.md). Pedido do usuário de 29/12/2026:
jogar na mesma LAN de forma simples e automática, sem senha e sem preocupação
com trapaça. O criador da sala é o Administrador e o servidor.

**Estado:** REQ-LAN-1 a 6 estão implementados para macOS e Windows. Falta o teste
em computadores reais.

| Requisito | Conteúdo | Estado |
| --- | --- | --- |
| REQ-LAN-1 | O modelo da batalha aceita dois times de 1 a 4 pilotos | Implementado, com HUD, loading e resultado |
| REQ-LAN-2 | Salas abertas na rede aparecem sozinhas no lobby; Go To aceita o endereço | Implementado (macOS e Windows) |
| REQ-LAN-3 | Só o Administrador muda título, mapa, tipo de jogo e tamanho (1vs1 a 4vs4) | Implementado |
| REQ-LAN-4 | Todos jogam a mesma partida, com a ordem definida pelo Administrador | Implementado |
| REQ-LAN-5 | Em rede, trocar de janela avisa e não pausa; o sistema chama o jogador quando os outros dependem dele | Implementado |
| REQ-LAN-6 | Queda de jogador, queda do Administrador e versões diferentes têm resposta clara | Implementado |

O usuário aprovou a proposta em 29/12/2026. A partida só começa com todas as
vagas ocupadas por pessoas prontas; a CPU não completa times.

## Protocolo 5 (REQ-LAN-4 e REQ-TURN-1 a 4)

As [regras de dano, escudo e itens](TURN_RULES.md) mudaram em 01/01/2027. A pausa
do escudo entra na assinatura e no reparo da partida, e a faixa de mira entra no
reparo. Todos precisam atualizar o jogo. O restante do protocolo 4 não mudou.

## Protocolo 4 (REQ-LAN-1, 2, 4 e 6)

Correções da [revisão de 31/12](LAN_REVIEW_2026_12_31.md), com testes
em `test_lan_match` e `test_lan_room`. Todos precisam atualizar o jogo.
Permanecem os times intercalados, o sorteio de abertura e o desempate por assento.

- A assinatura confere resistência, minas, joias e próximo clima. Relógios
  puramente visuais ficam de fora. A iniciativa é arredondada em unidades
  do cliente para distinguir 9 de 10 na escolha de retorno.
- O período do clima e de Thor é a quantidade inicial de pilotos. Uma saída
  mantém esse período. A oscilação do vento continua a cada turno.
- Só em `act/respawn`, `turn` identifica o turno da queda. O Administrador
  valida a queda e emite o comando no passo atual. Se um passe ultrapassa
  o clique, um aviso fica visível até a confirmação. Outra queda invalida
  o pacote anterior. O prazo de duas trocas começa na aceitação do X.
- A [iniciativa de retorno](JEWEL_IMPLEMENTATION.md) substitui a anterior
  na prévia e na agenda antes da escolha do próximo piloto.
- Go To entra na primeira sala compatível, aberta e com vaga. Durante 1,5 s
  aguarda outras respostas do mesmo endereço antes de explicar uma recusa.

## Sala em rede (REQ-LAN-2, 3 e 6)

- **Create** pergunta entre sala em rede e treino contra CPU. No Android abre
  direto o treino.
- **Descoberta:** o lobby pergunta por UDP a cada segundo (portas 27910 a 27913)
  e o computador do Administrador responde. Uma sala que para de responder some
  em 3,5 s. A busca usa o broadcast geral e o de cada interface, supondo /24.
- **Entrada:** ENet nas portas 27930 a 27933. O Administrador aplica os pedidos e
  devolve a sala inteira. Ele é o único com a versão final do estado.
- **Go To** abre com o último endereço que respondeu, já selecionado para trocar.
  Extensão declarada, para redes sem broadcast, em que o endereço era digitado
  toda vez. Um endereço sem resposta não é guardado.
- **Regras** em `scripts/net/room_state.gd`: entra no time com menos gente;
  mudar mapa, tipo ou tamanho desfaz o Ready de todos. A confirmação traz essas
  três escolhas para o Administrador rejeitar um Ready atrasado. Time, mobile e
  itens desfazem o Ready do próprio piloto. A sala só encolhe se todos couberem.
- **Versão diferente:** a sala aparece marcada e não aceita entrada.
- **Quedas:** sair avisa na hora. Uma queda silenciosa leva até uns 17 s para ser
  notada, folga para quem está carregando ou arrastando a janela. Se o
  Administrador sai, todos voltam ao lobby com a explicação.
- **Permissões:** a tela avisa que o sistema pode pedir acesso à rede local. O
  pacote macOS declara o motivo em `NSLocalNetworkUsageDescription`.
- **Dados recebidos** passam por tamanho máximo e limpeza de texto, mapa, mobile
  e itens. Não há proteção contra trapaça.

Limite: redes que isolam aparelhos (Wi-Fi de visitantes) impedem até o Go To.

## Batalha em rede (REQ-LAN-4, 5 e 6)

- **Início:** o Administrador sorteia mapa, mobiles Random, nascimentos e semente
  e envia o plano. Cada computador monta a mesma partida e avisa quando carregou.
  O relógio só anda quando todos avisaram, ou depois de 25 s.
- **Passos:** a partida anda em passos de 1/60 s. O Administrador decide em qual
  passo cada comando acontece e envia a lista; os outros repetem os mesmos passos
  (`scripts/net/lan_match.gd`). Um comando de convidado vale quando volta do
  Administrador.
- **Conferência:** no começo de cada turno todos comparam uma assinatura do estado
  (`scripts/net/match_state.gd`). Quem diverge recebe o estado inteiro e continua.
  Isso cobre diferenças de arredondamento entre sistemas.
- **Comandos:** só o piloto da vez comanda, com exceção do retorno no JEWEL.
  O movimento contínuo termina na troca de turno, inclusive ao passar a vez.
- **Janela:** trocar de janela ou abrir opções não pausa. Fora da janela aparece um
  aviso. O sistema chama a atenção para o jogo em três momentos: a sala pode
  começar (só o Administrador), a partida abriu e chegou a vez do piloto.
  Sair da janela cancela a carga em andamento sem atirar, como na pausa do treino:
  a soltura da tecla não chega ao jogo e o tiro sairia sozinho a 100%.
- **Quedas:** quem sai perde o mobile e o time continua. No JEWEL o mobile não
  volta. Um time sem pilotos perde. Se o Administrador sai, a partida acaba sem
  XP nem gold e todos voltam ao lobby.
- **Resultado:** mostra os dois times. O XP é o da dificuldade Normal (120, 70 ou
  45), adaptação declarada. OK volta à sala, que reabre para nova partida.
- **Clima:** a sala em rede usa sempre o clima original do mapa.

Limites: não se entra em partida em andamento; a mira dos outros não aparece antes
do tiro; se o computador do Administrador travar, todos esperam.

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

## Revisão do PR #100 (31/12/2026)

O protocolo 3 alterou a confirmação da sala e a assinatura da partida. Uma sala com
outro protocolo aparece como incompatível mesmo com a mesma versão do aplicativo.

- O convidado confere se o turno mudou no mesmo passo que no Administrador.
  Uma divergência no fim bloqueia resultado e recompensa até a correção. Se
  o Administrador cair nesse intervalo, o convidado volta ao lobby sem prêmio.
- A assinatura considera também direção, inventário, comando, retorno JEWEL,
  ouro e as duas máscaras de terreno. O reparo valida modelo, clima e estrutura
  dos pilotos antes de gravar. Se o reparo for inválido, a tela avisa e sai da sala.
- Uma saída durante um tiro não conta como abate. No JEWEL quem saiu deixa a
  fila sem consumir turnos de clima ou de retorno dos demais.

Regressões em `test_lan_room` (Ready em trânsito), `test_lan_match` (passos,
quedas, reparos e resultado) e `test_lan_scene` (perda do Administrador antes
da confirmação). O protocolo continua destinado a uma rede local de confiança.

## Validação local (29/12/2026)

Container Linux, Godot 4.7.2 sem janela. `test_teams` cobre tamanhos, ordem,
eliminação, ouro, JEWEL, Team Teleport, repetição de um 4vs4 e nascimento nos
22 mapas. Para o 1×1, um roteiro temporário comparou 32 partidas antes e depois
da mudança (16 mobiles, SOLO e JEWEL, comandos sorteados e pouca vida): eventos,
atores, ordem, RNG, ouro e terreno iguais. O roteiro não busca tiros da CPU;
isso fica para as 103 partidas do CI.

Batalha em rede: `test_lan_match` joga duelos com os 16 mobiles, SOLO e JEWEL, e um
4vs4 com oito computadores simulados, atraso variável e ritmos diferentes; o estado
final é idêntico byte a byte e nenhum pediu correção. Também estraga um deles de
propósito e confere a recuperação. `test_lan_scene` joga pela tela, como
Administrador e como convidado. Um roteiro temporário jogou partidas 2vs2 com quatro
processos: em quatro computadores virtuais e, depois, com 4% de pacotes perdidos e
10 a 70 ms de atraso. O resultado foi igual em todos. Tudo rodou em Linux x86_64;
a igualdade entre macOS ARM e Windows ainda não foi medida.

Em 01/01/2027, `test_lan_scene` falhou no Windows e no macOS do CI do PR #114. A causa
reproduzida são duas esperas do próprio teste. O convidado pode seguir até 6 passos atrás (`BUFFER`), e o
teste exigia o mesmo passo com os dois andando. Ele também saía com o tiro ainda no ar:
em 28 de 400 sorteios isso passa dos 5 s de espera. Agora o Administrador para até o
convidado alcançar, e a saída só ocorre com os dois tiros no chão. Nenhuma das 35 partidas
da sonda, com quadros normais ou lentos, divergiu ou pediu reparo.

Sala em rede: `test_lan_room` cobre regras, busca e conexão; `test_lan_scene`,
as telas. Um roteiro temporário abriu quatro jogos, cada um em um computador
virtual da mesma rede: dois acharam a sala por broadcast e um entrou por Go To;
título, mapa, times e Ready chegaram a todos; um jogo encerrado à força saiu da
sala em 17 s; a saída do Administrador devolveu os outros ao lobby. Não houve
teste em macOS, Windows ou Wi-Fi reais, nem com o firewall deles.
