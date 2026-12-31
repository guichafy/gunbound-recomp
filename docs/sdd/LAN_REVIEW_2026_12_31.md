# Revisão da LAN após o protocolo 3

31/12/2026 · Base `74659cdc` · [REQ-LAN-1 a 4 e 6](LAN_MULTIPLAYER.md).
Este registro descreve a reprodução no protocolo 3. Os itens 1 a 5 foram
corrigidos no [protocolo 4](LAN_MULTIPLAYER.md). No item 6 o usuário decidiu
manter a ordem inicial atual.

| Prioridade | Achado | Evidência |
| --- | --- | --- |
| Alta | A conferência pode aceitar estados que dão danos diferentes | Dois modelos Godot com divergência induzida |
| Alta | Em 2×2 a 4×4 o clima avança cedo demais | Cliente e reprodução no Miramo A |
| Média | A troca de turno pode descartar o clique de retorno no JEWEL | Mensagem atrasada no Godot |
| Média | A volta no JEWEL não recalcula a iniciativa como no cliente | Análise estática até a gravação na fila |
| Baixa | Go To pode escolher a sala cheia mesmo com outra livre | Duas salas simuladas no mesmo endereço |
| Decisão de jogo | Sortear a fila inicial inteira ou manter os times intercalados | Cliente, emulador e Godot |

## 1. Conferência do estado antes do próximo tiro

[MatchState.signature](../../scripts/net/match_state.gd#L93) compara o vento
atual, a quantidade de minas e o placar JEWEL. Ficam de fora dados que já
influenciam o combate antes de uma diferença aparecer no HP ou no placar.

Em SOLO 2×2, apliquei `IceEffects.t2` só no convidado. Os estados completos
eram distintos. No passo 1, o convidado recebeu a conferência do Administrador
e pediu **zero reparos**. Uma explosão central de potência 100, raio 25 e
máscara 2 causou 100 no Administrador e 105 no convidado, conforme
[Damage.blast](../../scripts/damage.gd#L50) e [IceEffects](../../scripts/ice_effects.gd#L43).
Isto prova a lacuna na detecção. A frequência de desvios espontâneos entre
plataformas continua desconhecida.

Três outras alterações mantiveram a assinatura igual. Mover uma mina 50 px
mudou o [contato](../../scripts/raon_effect.gd#L152) de piloto 0 para nenhum.
Somar 50 de dano a uma joia conservou o placar. Avançar o cursor do clima
em três posições conservou o vento atual.

**Correção proposta.** Incluir a resistência por tipo, o estado das minas
que define contato e detonação, os dados de jogo das joias e os campos que
determinam o próximo clima. Preservar o arredondamento e excluir animações.
Em `test_lan_match`, variar um campo por vez e exigir pedido de reparo e
igualdade após a resposta. Conferir também que uma diferença só visual não
pede reparo. O envio do estado completo já inclui esses dados.

## 2. O calendário depende do número de pilotos

O receptor de `0x3432` em `0x4d38c0` lê, logo após o mapa, uma contagem
de 16 bits sem sinal e a guarda em `contexto+0x473a0` (`0x4d407c–0x4d408d`).
O laço de pilotos usa o mesmo campo como limite em `0x4d4498–0x4d44ba`.
Para uma partida iniciada com N pilotos e contador t a partir de zero,
as instruções mostram o seguinte.

| Consumidor | Regra observada |
| --- | --- |
| `0x41f216–0x41f2a6`, `0x4d0bff–0x4d0c86` | Posição no calendário de oito entradas igual a `(t / N) & 7`, com divisão inteira |
| `0x4d0ce3–0x4d0d09`, `0x4d0d39–0x4d0d4a` | Avança o cursor em três quando o resto é zero. Depois incrementa o contador de turnos |
| `0x41f402–0x41f465` | Prepara o próximo vento quando `(t + 1) % N == 0` |
| `0x4cee91–0x4cef75` | A transição do Thor também depende de N, com o contador já incrementado |

[MageWeather](../../scripts/mage_weather.gd#L19) conserva o período 2 do
treino. [Match.start_config](../../scripts/match.gd#L232) não o redefine.
Em Miramo A, SOLO 2×2, quatro Raon, RNG da sala 46, semente da partida
`624921568`, plano serializado e quatro passes, os cinco primeiros turnos
deram vento, vento, tornado, tornado e Thor. O cursor foi `3,3,6,6,9`.
Com N = 4, o esperado para o cursor é `3,3,3,3,6`. Os nomes dos climas
são observações do Godot com a semente local.

**Correção proposta.** Definir o período pelo total inicial de participantes
antes de `weather.setup`. Preservar a oscilação por turno e o prazo próprio
do JEWEL. Verificar t = N−1, N e N+1, previsão, cursor e
[Thor](../../scripts/mage_weather_effects.gd#L89). A primeira troca de
posição cai no turno 3, 5, 7 ou 9 para 1×1, 2×2, 3×3 ou 4×4. Não encontrei
reescrita direta de N após uma saída. Falta observar essa situação no cliente.

## 3. Retorno JEWEL em trânsito

[Actions.choose_respawn](../../scripts/net/lan_match.gd#L371) aceita o clique
enquanto o piloto aguarda. Se outro piloto passa antes da entrega,
[o Administrador](../../scripts/net/lan_match.gd#L226) descarta a ação pelo
turno antigo. [A cena](../../scripts/game.gd#L1612) já consumiu o clique.
Na reprodução, o envio de X = 550 teve sucesso, o prazo ficou em −1 e só um
segundo clique agendou o retorno. A rejeição de comandos antigos é deliberada
no [contrato de participantes](PARTICIPANTS_77.md).

**Correção proposta.** Mostrar que a escolha ainda precisa de confirmação
se a vez mudou sem o X aceito. Se houver reenvio automático, vinculá-lo à
mesma queda e emitir um comando novo. Testar entrega antes e depois de um
passe, clique repetido, nova queda e saída. Manter a proteção de turno dos
demais comandos. O cliente envia o prazo e o X em `0x8408`
(`0x4ba8d2–0x4ba96c`). Isso confirma o prazo de duas trocas no JEWEL,
sem estabelecer uma política de reenvio para a LAN.

## 4. Iniciativa ao voltar no JEWEL

O [contrato anterior](../jewel-implementation/lifecycle/CONTRACT.md) rastreou
o atraso até `ator+0xbfb8`. A leitura seguinte explica para que ele serve.

1. Em `0x4ba984–0x4ba9c6`, se a iniciativa do piloto for menor que 10 na
   comparação sem sinal, o campo vale 10. Caso contrário recebe metade do
   cálculo de `0x45d360(0)`, truncada para zero.
2. `0x4b6275–0x4b62bf` guarda o campo na fila. `0x4ce415–0x4ce41b` aceita
   prazo já atingido. Ao reativar o piloto, `0x4ce496` marca o retorno e
   `0x4ce579–0x4ce57f` copia o atraso para o ator.
3. `0x461d67` chama `0x45cb50`. No ramo de aterrissagem com a marca de
   retorno, `0x45ce49–0x45ce6d` grava na iniciativa do assento o resultado
   de `0x4257b0` mais o atraso. Essa função lê oito valores com passo
   `0x224`, ordena sem sinal (`JBE`) e retorna o segundo menor, inclusive
   em empate (`[ESP+0x14]` de um vetor iniciado em `[ESP+0x10]`).

[MatchMode.begin_turn](../../scripts/match_mode.gd#L67) restaura energia,
escudo e posição. A iniciativa permanece a da agenda comum, que cobra
[passes durante a espera](../../scripts/match.gd#L656). Isso pode mudar quem
atira após a volta. Antes de portar, testar a fronteira 9/10, empates e
assentos vazios com valores nativos e conferir a conversão para as
[unidades do projeto](../../scripts/delay_units.gd). Evitar somar o atraso
de retorno aos passes já cobrados sem verificar a ordem de atualização.

**Conversão adotada no protocolo 4.** Em `0x40d9b8–0x40d9bf` o cliente
inicializa `0xe9ba40` com 10. Em `0x45d56c–0x45d581` multiplica o custo
por esse valor. O porte já divide o custo por 7,5. Assim uma unidade da
agenda equivale a 75 unidades nativas. A leitura de `+0x621e0` em
`0x4ba9ae` usa o piloto controlado, conforme a gravação em `0x421733`.
O [modelo](JEWEL_IMPLEMENTATION.md) usa o último tiro desse piloto como
aproximação do estado do cliente ao escolher X.

## 5. Go To com várias salas no mesmo computador

[LanBrowser.at](../../scripts/net/lan_browser.gd#L124) fica com a última
sala compatível. Com uma sala 1/2 seguida de outra 2/2, ambas abertas e
compatíveis no mesmo IP, devolveu a 2/2. [LanScreens](../../scripts/lan_screens.gd#L183)
também encerra a busca assim que chega uma compatível, mesmo sem vaga.

**Correção proposta.** Priorizar sala compatível, aberta e com vaga.
Durante a janela de coleta, esperar outra resposta se a primeira sala
estiver cheia ou jogando. Testar as duas ordens e respostas em quadros
diferentes em `test_lan_room`. A mudança é local ao lobby.

## 6. Ordem inicial e regras que vale preservar

O cliente lê um valor por assento depois de X e Y (`0x4d43bd–0x4d43c4`).
`0x4d4b06` chama `0x420280`, que o copia de `+0x58b40` para a iniciativa
em `+0xebef4`. `0x4204d5–0x420507` compara esses valores ao ordenar.
O [emulador Serv2](https://github.com/jglim/gunbound-server/blob/46af0e758643563666723efecd7a32a3debb939a/GunBoundServer/gameserver.py#L609-L658)
sorteia a permutação inteira separadamente dos nascimentos. A distribuição
usada pelo servidor oficial permanece desconhecida.

Na LAN, [o plano](../../scripts/net/lan_match.gd#L52) intercala os times,
[a abertura](../../scripts/match.gd#L258) sorteia um piloto e
[os empates](../../scripts/turn_table.gd#L20) seguem os assentos. Recomendo
manter essa escolha até decidir se dois aliados podem abrir em sequência.
Para experimentar a permutação, usar uma ordem separada dos assentos, sem
trocar piloto, equipe ou nascimento. Conferir a fila no HUD e no modelo.

O cliente distingue Ready (`0x3230`) de Start (`0x3430`) e verifica os oito
slots e o limite de quatro por equipe antes do Start
(`0x4d563d–0x4d569e`, `0x4db4b0`, `0x4db570`). Manter a [exigência local
de times completos](../../scripts/net/room_state.gd#L104), a confirmação
das regras e a autoridade do Administrador sobre o resultado.

## Fontes, reprodução e limites

- [TestClient](https://github.com/jglim/gunbound-launcher/tree/2bc43c490ba727d6fce1a5b47ed9dc577d0f9cc1/TestClient),
  `GunBound.gme` x86 LE32, base `0x00400000`, endereços VA. SHA-256 conferido
  `4af6283dfd151f5256b9bc0da8d07fff16384950c00da3b2baae825f5fc0fcde`.
- Ghidra 12.2 headless, JDK 25, [runner do projeto](../../.codex/skills/gunbound-client-port/scripts/run_ghidra.py).
  Para repetir, usar as entradas abaixo em `--functions`, uma saída nova por
  linha. As buscas preliminares não identificaram automaticamente todos os
  métodos. Entradas indicadas após conferir a tabela em `0x5569f8` e os
  prólogos. Nos três extratos finais, `run.json` e `manifest.json` têm
  `ok=true`. Binário e extratos ficaram em `.tools/lan-review/`, fora do Git.

| Extrato | Entradas | Opções adicionais |
| --- | --- | --- |
| verified | `0x4d38c0 0x420280 0x4203b0 0x41f200 0x4cee30 0x4d0a10 0x4d54c0 0x4d54e0` | `--seed-known-entries --data 0x5569f8:24` |
| returns | `0x4db4b0 0x4db570 0x4ce3d0 0x4b97d0 0x4b5460 0x4ccc60` | `--seed-known-entries` |
| landing | `0x461ca0 0x45cb50 0x4257b0 0x45d360` | Nenhuma |

Godot 4.7.2 Linux sem janela, projeto mínimo com cópias idênticas dos scripts
e perfil isolado. Sondas temporárias `review.gd` (terreno procedural) e
`room.gd` (Miramo A) em `.tools/lan-review/model/`. Ambas chegaram ao fim
sem erros. Somente modelagem local e mensagens em memória. Sem execução
do cliente Windows, partidas completas, rede física ou CI. A validação das correções posteriores
está no [handoff](HANDOFF.md).
