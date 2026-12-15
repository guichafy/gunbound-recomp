# Participantes e comandos locais

[Issue #77](https://github.com/guichafy/gunbound-recomp/issues/77). Base
`df0a2d88`. Escopo offline para dois atores. Transporte, autenticação,
controles de um segundo jogador na interface e persistência de replays
ficam fora desta entrega.

## Plano e critérios

1. Resolver seed, estado do gerador após os spawns, mapa, modo, abertura,
   clima e participantes antes do loading. Copiar inventário, equipamento,
   atributos e bônus. Comparar o estado inicial com os 103 casos da base.
2. Associar custo fixo, suspensão do relógio durante a busca e retorno
   automático JEWEL ao controlador CPU em qualquer lado. Manter a busca
   isolada e a sala com um jogador e uma CPU.
3. Identificar cada comando por sessão, ator, turno e sequência por ator.
   Recusar duplicatas, atrasos, lacunas e autoria inválida sem efeitos.
   Aceitar a escolha manual de retorno fora da vez apenas durante a espera
   JEWEL no turno corrente. Usar a identidade da sessão ao premiar.
4. Executar duas simulações headless por modo com os mesmos comandos e
   passos. Comparar eventos, RNG, iniciativa, posições, HP, terreno e
   placar. Exercitar troca de sessão, recompensa, loading e as 103 partidas.

## Configuração e execução

`MatchConfig.participant` normaliza o mobile e os itens, copia o equipamento
e soma os bônus com sinal aos atributos já saneados. Os limites são os de
`Attributes.with_equipment`. Os dois participantes podem usar `LOCAL`.
A sala continua criando um `LOCAL` com o perfil do jogador e uma `CPU`
com o piloto padrão e barra vazia.

`MatchConfig.resolve` produz um dicionário somente para leitura com os dois
participantes, a seed efetiva, o estado do RNG, a dificuldade, a política
de abertura, o modo, o clima e os pontos de spawn. O loading usa esse
objeto para exibir pilotos, nomes e marcadores. `Match.start_config` usa
o mesmo objeto para criar o terreno e novos atores mutáveis. O adaptador
`Match.start` mantém as chamadas posicionais das fixtures e dos simuladores.

| Entrada | Ordem dos sorteios |
| --- | --- |
| Sala com loading | Mobiles aleatórios, mapa aleatório se escolhido e spawns pelo RNG da sala |
| Início direto com Random de mapa | Mapa e spawns antes dos mobiles, pelo RNG da sala |
| Início direto com mapa fixo | Mobiles pelo RNG da sala e spawns pelo RNG da partida |
| Abertura aleatória | Após o preparo do clima e do modo, pelo RNG da partida |

A posição do RNG depois dos spawns permite repetir um início direto sem
consumir esses sorteios duas vezes. O Miramo conserva uma escolha por lado.
O modo procedural continua disponível para testes. A previsão copia os
controladores e o turno para reproduzir o retorno JEWEL. O worker recebe
somente o plano com seu snapshot privado. `CpuTurn` inicia a busca apenas
para a CPU. Os testes de partidas completas ainda podem usar o planejador
para simular a escolha de um humano. Uma conclusão de busca de outra sessão,
turno ou ator é descartada antes de aplicar erro de mira ou avançar o RNG.

## Contrato dos comandos

A identidade local da sessão muda em cada início, mesmo com a mesma seed.
Ela também identifica a recompensa no perfil. O número do turno começa em
1 e a sequência de cada ator começa em 0 a cada turno. `TurnActions` liga
a origem da entrada ao modelo, ator, sessão e turno. `command` carimba a
ação na emissão e `submit` exige o próximo número exato do ator. A validação
fica na thread principal. Todos os controles do mesmo ator compartilham
o contador, inclusive se forem recriados.

| Situação | Decisão |
| --- | --- |
| Sessão, controlador, ator ou turno incorreto | Rejeitar sem alterar o modelo |
| Sequência repetida ou adiantada | Rejeitar sem enfileirar e manter o próximo número |
| Ação inválida ou impedida pelas regras | Rejeitar sem gastar sequência |
| Movimento, giro, item, tiro ou passe | Exigir a vez e a fase de mira, sem espera JEWEL |
| Retorno JEWEL manual | Exigir espera sem seleção prévia, coordenada finita e turno corrente, mesmo durante a vez do outro ator |
| Fim de partida | Premiar somente na fase final, preservar os pontos já mostrados e permitir nova tentativa se a gravação falhar |

Os comandos são locais e pressupõem uma origem confiável. A ordem entre
atores vem da entrega na thread principal. No replay, repetem-se as ações
e os passos de simulação em uma sessão nova. Identificadores de sessão
anteriores permanecem inválidos. Os testes não estabelecem sincronização
entre plataformas, segurança de rede ou determinismo com outros passos de
relógio.

## Validação local

`test_match_sessions` executa dois turnos em duas instâncias independentes
por modo, com seed 46 e dois controladores locais. Compara os eventos
acumulados de cada turno, os relógios, o RNG, a iniciativa, os atores
(incluindo posição, HP e inventário), as duas máscaras do terreno e o
estado JEWEL. Exige cratera nos dois modos, queda de HP em SOLO e alteração
do placar em JEWEL. Cobre também CPU no primeiro lado, item do segundo
participante, troca de sessão, término atrasado de busca e retorno fora da vez.

As 103 aberturas comparadas com `df0a2d88` geraram logs idênticos com SHA-256
`69887317abf4682f29a94c18fba0987f5803f9fd122772d222422a006eb66c41`.
O probe local registrou seed, RNG, mapa, modo, iniciativa, vento, atores,
estado JEWEL e eventos. O PCK temporário do preset macOS foi executado
fora do checkout em perfil isolado. Passaram lobby, sala, loja, mídia dos
16 mobiles, 48 tiros, mapas e JEWEL, incluindo a transição de loading
para Meta Mine B. O aplicativo e o ZIP de distribuição permanecem intactos.

Na primeira verificação de loading, a comparação direta de arrays distinguiu
pesos inteiros de valores numéricos lidos do JSON. O teste compara os sete
pesos como inteiros. Em outra reprodução, reenviar o evento de fim zerou o XP
exibido e entregá-lo durante a revanche alterou o perfil. Os dois casos
passaram após proteger o consumo do evento em `game.gd`.

### Regressão de 15/12/2026

Godot 4.7.2 e Python 3.12.12 no macOS. O comando
`scripts/ci/check.py --workers 8` concluiu em 629,577 s. O relatório
local em `.tools/check-logs/report.json` registrou 426 scripts compilados,
148 suítes Godot, 93.124 verificações e 103 partidas, sem falhas. Cada
identificador corresponde ao inventário esperado, com 13 regressões,
16 casos de elenco, 44 de mapas e 30 JEWEL. Os 276 testes Python passaram
sem skips, com 65% de cobertura de `scripts/ci`. O maior quadro medido
em `test_performance` foi de 2,307 ms.

Os ajustes finais da cena para Random e para a entrega repetida do resultado
ocorreram enquanto a regressão rodava. A verificação adicional compilou
os 21 scripts alterados e repetiu os testes pertinentes de sessão, loading,
cena e resultado, além do smoke final do PCK. Logs em `.tools/focus77`
e `.tools/package77`. Sem publicação, execução remota da #77, validação
audiovisual ou entrega de um novo aplicativo.
