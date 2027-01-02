# Entregas e próximos trabalhos

## ITEM LOCKED opaco e bloqueio de tiros através do terreno — ADR-191 (02/01/2027)

- [x] Restaurar preto opaco em `MatchStatus.png` e `MatchStatus.webp`, atualizar
  importador (`import_xfs_items.py`), `folhas.py`, manifestos e testes de fonte/ativos.
- [x] Impedir travessia de paredes/cristas na boca de 38 px (`Match._consume_barrel_hit`)
  e na varredura nativa (`AdukaCombat.terrain_sweep_1px`, `GrubFlight._terrain_sweep_1px`),
  atualizando `PROTOCOL` para `6`.
- [x] Adicionar testes de regressão em `test_aduka_combat.gd`, `test_grub_flight.gd`,
  `test_client_item_assets.gd` e `test_cpu_tactics.gd` (`sea_of_hero_a`).
- [ ] Confirmar suítes Godot, 103 partidas e pacotes macOS/Windows/Android no CI do PR.

## Feedback do CI — ADR-190 (01/01/2027)

- [x] Implementar [A, B e C](CI_SPEEDUP_AB.md#feedback-de-pr), verificar as
  filas com tempos gravados e a rejeição de relatórios parciais.
- [x] Validar 75 testes focados, lint, arquivo e linha em projeto Godot mínimo.
- [ ] No CI, confirmar as 103 partidas, automação completa, pacotes, smokes,
  aquecimento na main e tempo entre primeira falha e fim do PR.

## Gravação do perfil e endereço do Go To — REQ-10 e REQ-LAN-2 (02/01/2027)

- [x] Reproduzir a perda do perfil com uma gravação cortada e manter o arquivo anterior.
- [x] Oferecer no Go To o último endereço que respondeu.
- [ ] Bateria completa e pacotes no CI.

## Troca de mobile na sala — REQ-HD-BETA (01/01/2027)

- [x] Medir a travada e separar leitura, envio à GPU e desenho.
- [x] Usar só os quadros do idle na sala e no loading ([medidas](MOBILES_HD_BETA.md)).
- [x] Ler os corpos da batalha em segundo plano durante o loading.
- [ ] Bateria completa no CI e aceite do usuário.
- [ ] Decidir se o Android deve manter mais sprites na memória para trocar sem pausa.

## Tamanho do pacote — REQ-HD-BETA e REQ-DS-1/3 (01/01/2027)

- [x] Medir o PCK publicado por pasta e isolar o aumento da 0.28.0.
- [x] Comprimir as folhas grandes da arte nova e tirar reservas sem uso ([ADR-188](DECISIONS.md)).
- [x] Comparar os dois pacotes e rodar o smoke completo no PCK novo.
- [ ] Bateria completa e pacotes no CI, e aceite visual do usuário.

## Otimização do CI e estratégia de testes — Pacote A + B / ADR-187 (01/01/2027)

- [x] Diagnosticar gargalos reais das execuções de CI dos PRs #110/#111 e registrar [CI_SPEEDUP_AB](CI_SPEEDUP_AB.md) e [ADR-187](DECISIONS.md).
- [x] Otimizar caminhos quentes da simulação (`Terrain` undo-log em snapshot, cache procedural e cache clássico de 1 entrada; `FlightSnapshot.capture_for_prediction`; cache de suporte em `Match`; cache de TOC e laço quente em `gunbound_xfs.py`).
- [x] Paralelizar `check.py` (parse em lote via `tests/support/parse_check.gd` com fallback individual, suítes paralelas com `SERIALIZED_SUITE_GROUPS`, testes Python de assets paralelos fora do `coverage` e `--platform-suites`), estender `match_groups.py` para `linux` + `--no-import`, e filtrar imagens por `--api` em `android_tools.py` + `--ui-report-api24` / cert-only `--finalize` em `android_package.py`.
- [x] Refatorar `.github/workflows/desktop.yml` (`automation` ∥ `version`, `test-groups` Linux + `verify-tests`, `desktop` nativo em paralelo com suítes OS-sensíveis + pacote/smoke, fan-out Android `android-build` → `api36` ∥ `api24` → `android`, caches verificados) e criar `.github/workflows/desktop-nightly.yml` (matriz completa macOS + Windows).
- [x] Criar `tests/test_prediction_cache.gd` (+ `.uid` e registro em `tests/suites.txt`) e `tests/test_ci_xfs_perf.py`; atualizar e expandir os testes `test_ci_*`.
- [x] Validação local leve: `actionlint`, `py_compile` e 126/126 testes unitários executáveis sem `cv2`/`coverage` passaram.
- [ ] Rodar bateria completa, `ruff`, `coverage`, `cv2`, `test_prediction_cache.gd`, `parse_check.gd`, pacotes macOS/Windows e fan-out Android no CI de um PR e medir o tempo real ponta a ponta (cache frio e quente).
- [ ] Validar promoção na `main` e primeira execução agendada/manual de `desktop-nightly.yml`.

## Dano, escudo, vida e itens por rodada — REQ-TURN-1 a 4 (01/01/2027)

- [x] Executar no PE as funções de mira, itens, escudo, EMP, Vida e Bunge.
- [x] Aplicar as quatro mudanças aprovadas ([ADR-186](DECISIONS.md), [regras](TURN_RULES.md)).
- [x] Mostrar a faixa de 80% na mira de Bigfoot e Nak.
- [x] Bateria completa e 103 partidas por plataforma no CI do PR #110.
- [x] Cobrir o alcance de 15 a 55 na mira do JD, nos dois modos gráficos.
- [ ] Partida em rede com o protocolo 5 em computadores reais.
- [x] Identificar o sinal `5b818`, que soma 15% à explosão. Nada no cliente o liga ([prova](TURN_RULES.md)).
- [x] Melhorar a mira da CPU por dificuldade ([ADR-189](DECISIONS.md), [medidas](CPU_TACTICS.md)).
- [ ] Jogar contra a CPU nos três níveis e confirmar o equilíbrio.

## Encaixe do piloto — REQ-19/20/39/45 e REQ-HD-BETA (01/01/2027)

- [x] Comparar os 16 mobiles e as peças HD do avatar com a soma do cliente.
- [x] Corrigir encaixe, destruição e registro das peças HD ([ADR-185](DECISIONS.md)).
- [x] Conferir 14 combinações de pose por mobile nos dois modos gráficos.
- [ ] Bateria completa no CI e aceite visual do usuário.
- [x] Animar a órbita de Orbiting Moon nos novos gráficos.
- [x] Isolar `test_roster`. A segunda execução no mesmo checkout falhava.

## Escala do Nak — REQ-43 e REQ-HD-BETA (01/01/2027)

- [x] Medir os 16 mobiles contra o cliente nos dois modos gráficos. Só o Nak divergia.
- [x] Corrigir a escala do corpo, da luz e do piloto ([ADR-184](DECISIONS.md)).
- [ ] Bateria completa no CI e aceite visual do usuário.

## Controles da sala — REQ-MAPS-45.3 e REQ-LAN-3

- [x] Reproduzir as setas cinzas e os cliques indevidos na prévia.
- [x] Alinhar desenho, permissões e retorno do modal no treino e na sala LAN
  ([ADR-183](DECISIONS.md)). 519 verificações Godot e seis testes Python
  passaram. Capturas em clássico e beta com estados de sala simulados.

## Multiplayer em rede local — REQ-LAN-1 a 6 (29/12/2026)

- [x] Regras de equipe de 1vs1 a 4vs4 no modelo ([ADR-180](DECISIONS.md)).
- [ ] Bateria completa e as 103 partidas no CI.
- [x] Fechar com o usuário o [desenho da rede](LAN_MULTIPLAYER.md).
- [x] Sala em rede: busca, entrada, times, Ready e poderes do Administrador (ADR-181).
- [x] Batalha em rede, HUD, loading e resultado para até oito pilotos (ADR-182).
- [x] Revisar o PR #100 e corrigir Ready, movimento, quedas e confirmação do resultado no protocolo 3.
- [x] [Comparar clima, iniciativa e retorno JEWEL com o cliente e revisar sincronização e Go To](LAN_REVIEW_2026_12_31.md). Ordem inicial mantida por decisão do usuário.
- [x] Implementar as cinco correções no protocolo 4 e conferir os casos curtos no Godot 4.7.2.
- [x] Corrigir a detecção do botão de câmera no smoke Android com a captura do JEWEL do PR #103.
- [x] Igualar o custo de retorno JEWEL na previsão e no tiro real para humanos e CPU no PR #103.
- [x] Silenciar o lobby antes de iniciar a cena em `test_comfort` e verificar as três aberturas em isolamento.
- [x] Cancelar a carga do tiro ao sair da janela em rede (01/01/2027).
- [x] Chamar a atenção fora da janela quando a sala pode começar e quando a partida abre.
- [x] Repetir uma vez as leituras e a limpeza quando a conexão cai no smoke Android do PR #106.
- [ ] Testar sala e batalha em macOS e Windows reais, com o firewall ligado.
- [ ] Levar a rede local ao Android.

## Conforto e legibilidade — REQ-CONF-1 a 9 (29/12/2026)

- [x] Implementar os 14 itens aprovados pelo usuário ([ADR-179](DECISIONS.md)).
- [x] Criar `test_comfort` e passar as suítes curtas ligadas à mudança.
- [x] Conferir capturas nos dois modos gráficos, em português e inglês.
- [ ] Bateria completa e pacotes no CI.
- [ ] Conferir foco, F11 e janela em um computador real e obter aceite visual.

## Gênero na loja de avatares — REQ-38..41/46/47 (28/12/2026)

- [x] Filtrar loja e inventário pelo gênero do piloto ([ADR-178](AVATAR_OFFLINE_ACCESS.md)).
- [x] Impedir que vestir uma peça troque o gênero salvo.
- [x] Passar as 15 suítes curtas de loja, avatar e layout Android.
- [ ] Bateria completa no CI e aceite visual do usuário.

## Olhos dos avatares — REQ-DS-1/3/4 (27/12/2026)

- [x] Corrigir quatro cabeças e 29 retratos em [Novos gráficos](DESIGN_SYSTEM.md#olhos-dos-avatares).
- [x] Conferir alfa, dimensões, catálogo e leitura isolada no Godot. Passaram 21 testes Python.
- [x] Conferir os 29 retratos e as quatro cabeças no jogo com GPU e perfil isolado, em 24 capturas.
- [x] Reexportar e instalar o app macOS local 0.29.2. Verificar o ZIP, a assinatura e a inicialização.
- [ ] Validar os pacotes oficiais no CI e obter aceite visual do usuário.

## Design system e arte nova do jogo todo — REQ-DS-1 a REQ-DS-4 (24/12/2026)

- [x] Tokens, fonte, componentes, catálogo e carregador único.
- [x] Lobby, sala, configurações, loja, loading e resultado.
- [x] HUD, itens, clima, Thor, Jewel, patentes, partículas e 11 mapas.
- [x] Avatares HD com o balanço do cliente e 28 retratos que faltavam.
- [x] Teste que impede imagem ativa sem versão nova e skill do projeto.
- [x] Bateria completa e partidas no CI, com a opção desligada nas partidas.
- [x] Pacotes do macOS, do Windows e do emulador API 36 com a opção ligada.
- [x] Emulador API 24 no CI (PR 93).
- [x] REQ-DS-5/6. Corrigir cantos pretos, linhas tortas e telas sem tela cheia
  apontados pelo usuário nas capturas de 24/12/2026.
- [x] Bateria completa e pacotes no CI com os ajustes (PR 94).
- [x] App do macOS atualizado para a 0.29.1.
- [ ] Android físico e Linux.
- [x] Aceite visual do usuário (24/12/2026).

## Escurecimento do cenário no SS

- [x] REQ-19/20/44/45. Confirmar a [composição do SS](SS_SKY.md) com
  Ghidra, corrigir o desenho e comparar o mesmo disparo na GPU.
  Passaram 362 verificações locais.
- [ ] Validar partidas completas no CI e obter aceite visual do usuário.

## Login local no desktop

- [x] REQ-LOGIN-01. Criar [ícone, janela e cadastro](LOCAL_LOGIN.md),
  separar os perfis, entrar em tela cheia com o ID cadastrado e conferir
  o fluxo gráfico no macOS. Passaram 372 verificações focais e a
  conferência da assinatura do app e da cópia extraída do ZIP.
- [x] Confirmar com o usuário o ícone no Dock e o login após a instalação.
- [ ] Validar a matriz de CI, incluindo o pacote Windows e o Android.

## Retomada no Android

- [x] Reproduzir o falso OK no emulador API 36 do PR #82 e testar a seleção do botão nativo em vez do texto espúrio.

## Encerramento de test_weather_legacy

- [x] REQ-26. Verificar a liberação do áudio ao encerrar o teste de clima legado. Passaram 69 verificações locais.

## Contato dos seis fragmentos

- [x] REQ-04/05. Reproduzir no PE o dano do Armor no Bigfoot inclinado e corrigir a regressão de Miramo A.

- [x] REQ-04/05/08/19/45. Emular emissão e contato, corrigir o deslocamento
  vertical compartilhado e comparar os seis impactos em Miramo Town A.
  Oráculo reproduzido, Ruff e 5.168 verificações locais aprovadas.
- [ ] Conferir a matriz de partidas no CI após a mudança da caixa comum.

## Voo dos fragmentos do SS

- [x] REQ-04/08/19/45. Conferir velocidade e dispersão contra x86.
  Validar aceleração, previsão, acerto e erro de mira em 1.050 verificações locais.
- [ ] Conferir partidas completas no CI.

## Fragmentos do SS do Turtle

- [x] REQ-04/08/19/45. Reproduzir o dano zero, confirmar a rotina no PE
  e testar contato, escudo, HP e previsão. Passaram 923 verificações locais.
- [ ] Validar partidas completas no GitHub Actions.

## Dependências do CI — REQ-52

- [x] Revisar #70, #71, #72, #74 e #75 e validar as cinco versões juntas
  no Python 3.13 local, com 156 testes de automação aprovados.
- [ ] Confirmar o conjunto na matriz desktop e no Android pelo GitHub Actions.

## Testes desktop por categoria em paralelo

- [x] Dividir os testes do PR em quatro categorias por plataforma e
  conferir a união antes do pacote. Run 50525866301: os oito grupos
  passaram; o JEWEL no Windows levou 31,3 min.
- [x] Dividir o JEWEL em dois grupos pela paridade do shard.
- [ ] Medir no GitHub Actions o tempo até o check desktop e os minutos de
  runner das categorias.

## CI de PR e publicação na main

- [x] Separar validação e publicação e verificar o [merge do PR 81](CI_RELEASE_MAIN.md).
- [x] Promover na main os pacotes do run do PR com árvore, versão e
  SHA-256 conferidos (`promote.py`), com build sem suítes para forks.
- [ ] Confirmar a matriz no próximo PR e medir o fluxo de publicação no merge.

## Impacto dos 48 tiros

- [x] Rastrear no Ghidra as 48 armas e comparar o cálculo comum com x86.
- [x] Corrigir o dano por componente, atualizar os casos especiais e incluir
  testes de regressão. [Resultados e limites](SHOT_IMPACTS.md).
- [x] Registrar a [regra de validação local](../../AGENTS.md#validação-local-leve-e-ci-do-github)
  e interromper os dois grupos de processos locais a pedido do usuário.
- [x] Conferir os relatórios de macOS e Windows do PR 81. Em ambos,
  `test_native_weather_roster` passou e 102 das 103 partidas terminaram.
- [x] Reproduzir e corrigir a decisão diante de seis penalidades. Incluir
  registros de progresso nas partidas JEWEL. Suíte focal com 274 verificações.
- [ ] Conferir a partida 21 e o restante da nova execução no GitHub Actions.

## Carga no smoke Android — REQ-ANDROID-V1

- [x] Reproduzir a falha da execução 49467030727 e validar a leitura nas capturas das APIs 24 e 36.
- [x] Cobrir carga habilitada, desabilitada, ausente, ambígua, leitura expirada e falha de transporte.
- [ ] Validar o APK final com a correção nos emuladores do GitHub Actions.

## Participantes e comandos locais (#77)

- [x] Compartilhar a configuração resolvida entre loading e simulação.
- [x] Separar controle, inventário e regras de CPU dos índices de ator.
- [x] Reproduzir SOLO e JEWEL com dois controles locais e recusar comandos obsoletos.
- [x] Validar retorno fora da vez, recompensa única, snapshot e as 103 partidas.
- [x] Conferir o PCK temporário em perfil isolado fora do checkout.

[Resultados e fronteira do trabalho de rede](PARTICIPANTS_77.md).

## Mídia clássica e experimento de CI (#76 e #78)

- [x] Inventariar mídia, comparar RGBA, PCM e importações e separar os recursos comprovados.
- [x] Verificar os três presets, as contingências e o ZIP macOS extraído.
- [x] Medir os casos históricos e simular a fila única e os dois grupos por sistema.
- [x] Testar falhas de integridade e preservar os checks obrigatórios e a fila de main.
- [ ] Obter um terceiro par remoto de report.json e medir o experimento no GitHub antes de decidir a adoção.
- [ ] Acompanhar o empacotamento Windows e o Android no CI da branch.

[Resultados e limites locais](MEDIA_CI_76_78.md).

## Manutenção antes do online

- [x] Rastrear fontes, conferir os nove arquivos movidos e testar a inclusão no PCK.
- [x] Unificar entrada por turno, regra de spawn e executor de testes.
- [x] Validar HUD, loading, movimento, entradas atrasadas e falhas do harness.
- [x] Comparar filas preservando os 103 casos e registrar as limitações.
- [ ] Medir a fila no próximo CI. Acompanhar mídia, participantes e runners em
  [#76, #77 e #78](PRE_ONLINE.md).

## Confirmação de perfil no smoke Android 7

- [x] Reproduzir a geometria deslocada e a confirmação indevida do rascunho.
- [x] Esperar a restauração de Settings e conferir o apelido no lobby.
- [ ] Verificar a execução remota das APIs 24 e 36 no PR #67 e em `main`.

## Correção do Ice T2 e SS contra Knight

- [x] Distinguir ação EPA e tipo protegido e regenerar os controles do oráculo.
- [x] Corrigir dano, vulnerabilidade e reação nos consumidores de Ice T2/SS.
- [x] Repetir a matriz, as 103 partidas, a verificação GPU e o smoke macOS.

## Armor T1 e investigação do Knight (19/11/2026)

- [x] Corrigir o Armor T1 e reproduzir o contato, Ataque, Defesa e Force no Godot e no PE.
- [x] Corrigir a entrada de ação EPA do oráculo e identificar o problema separado de Ice T2/SS.
- [x] Repetir a matriz de 48 tiros, a regressão de 103 partidas e o smoke do pacote macOS.
- [x] Investigar e corrigir a seleção do alvo e a reação de Ice T2/SS. [Evidência](ICE_KNIGHT_EPA.md).

## Execução da matriz dos 48 tiros (19/11/2026)

- [x] Registrar o replay de Armor, validar os três consumidores numéricos no PE e cruzar clima, Ataque e Defesa no modelo.
- [x] Adicionar a regressão dirigida de Armor ao harness e ferramentas reproduzíveis de validação.
- [ ] Resolver as divergências comprovadas e fechar oráculos de estágio, variantes restantes e o cliente Windows inteiro. [Registro](SHOT_DAMAGE_VALIDATION.md).

## Instalação do smoke na API 24 (19/11/2026)

- [x] Confirmar o timeout em duas execuções e testar a seleção da instalação por arquivo apenas na API 24.
- [ ] Confirmar os cinco checks do PR e o smoke da main, incluindo a publicação pelo CI.

## Auditoria de força e dano dos 48 tiros (19/11/2026)

- [x] Inspecionar os 48 tiros, confrontar o DAT e os consumidores comuns pelo Ghidra e reproduzir o dano alto no Godot.
- [x] Definir a matriz de clima, Attack, Defense, escudo e produtores auxiliares em [SHOT_DAMAGE_AUDIT.md](SHOT_DAMAGE_AUDIT.md).
- [ ] Executar as quatro etapas do plano, começando pela regressão Armor T1. Registrar o primeiro estágio divergente e concluir os oráculos por família antes de declarar paridade.

## APK de teste nas releases do GitHub

- [x] Preparar publicação conjunta de macOS, Windows e Android de teste após os gates da main.
- [x] Vincular o APK público à inspeção e aos smokes nos emuladores API 24 e API 36.
- Acompanhar aceite físico e atualização com chave persistente na issue #56.


## Recuperação PR57 e recursos Android (17/11/2026)

Run126 passou fluxo completo API36/Linux x86; API24 boot interrompido por
timeout15s de leitura ADB. Corrigida repetição só da leitura, orçamento300s
preservado;130testes/16,111s e Ruff/diff aprovados. Gates remotos do novo SHA
e merge/main ainda pendentes. Evidência candidate-ui-ci-api36.json.

- [x] Reproduzir e corrigir fixture limpa, Windows Bash e instalação/AVD do SDK.
- [x] Carregar somente sprites apresentados no Android, mantendo assets/EPA.
- [x] Regressões de recursos130/0 e comparação GPU3/0, imagens finais idênticas.
- [x] Automação105/0 e Ruff/diff aprovados.
- [x] Regressão completa103partidas/92.895checks/233Python sem falhas; diagnóstico real aprovado.
- [x] API36 iniciou no Linux; corrigir backend SwiftShader legado e rótulos cortados a160dpi.
- [x] Smoke candidato final completo no AVD5554 e aviso SystemUI reproduzido/fechado via XML confiável.
- [x] Corrigir alias Windows e observação dos controles raster/pequenos, com117 testes CI aprovados.
- [x] Revisar dependências do checkout reduzido e recusar falso positivo de loja no lobby.
- [x] Cobrir navegação lenta no gateBack (RED27/2→GREEN28/0); faixa8suítes/787checks aprovada.
- [x] SmokeLinux completo do candidato e174 (SOLO/JEWEL/loja/perfil/Back/retomada),123testes CI e revisão aprovados.
- [x] Confirmar no observer final que OFF é aceito e ON recusado após endurecer a consulta.
- [x] Corrigir custo redundante do OCR/run121 sem aumentar timeout;125testes e replay do frameCI aprovados.
- [x] Reproduzir IME com teclado físico/run122 e configurar touch nas duas APIs;126testes e prova no mesmoAPK aprovados.
- [x] Investigar QWERTY extra do x86/run123; acrescentar supressãoPS2 e telemetria real de boot,126testes aprovados.
- [x] Tornar apenas coletas opcionais/proc não bloqueantes, com status explícito e127testes aprovados.
- [x] Comprovar no runner o perfil sem teclado físico e a abertura da IME após esse experimento (run125/API36).
- [x] Recusar frame antigo de pausa antes do próximoBack;128testes e replayLinux dos framesCI aprovados.
- [ ] Concluir os gates remotos do novo head nas APIs36/24 e nos desktops.
- [ ] Revisão independente, todos os gates do head final e merge protegido.
- [ ] Acompanhar CI da main e atualizar #56 com os limites remanescentes.

## Ajuste da primeira entrega para testes (15/11/2026)

- [x] Dispensar chave persistente/secrets em PR e main padrão, usando candidato com assinatura de teste automática.
- [x] Preservar assinatura obrigatória do APK, smoke/inspeção e seleção consistente API24/API36.
- [x] Manter assinatura estável e aceite físico somente no modo futuro de distribuição habilitada.
- [x] Revisão independente sem P1/P2; testes de matriz e shell aprovados, sem mudança de gameplay.
- [ ] Validar o fluxo na primeira CI remota do PR; distribuição estável e updates ficam na #56.

## Fechamento da primeira implementação Android (15/11/2026)

- [x] Aceite do usuário no emulador macOS: “Agora funcionou”.
- [x] Branch `codex/android-v1` sobre main `7d1e66d4`, preservando a correção JEWEL já integrada.
- [x] Criar [issue #56](https://github.com/guichafy/gunbound-recomp/issues/56) para assinatura/CI/update/aceite físico/publicação; atualizar [issue #55](https://github.com/guichafy/gunbound-recomp/issues/55) de HUD/ergonomia.
- [x] Corrigir e revisar a observação de logs compatível com Android7/API24, sem perder erros de processos anteriores.
- [x] Agregado final1055,875s/103partidas/140suítes/92.765checks/228Python/56%, zero falhas;100CItests/4,028s, Ruff/actionlint/whitespaceOK.
- [x] Preparar a entrega na branch `codex/android-v1` para push; PR e merge serão feitos pelo usuário, após checks remotos. Chave de distribuição não bloqueia esta entrega de teste.
- [ ] Resolver os gates da #56 antes de anunciar distribuição estável; secrets/variáveis são futuros e publicação oficial conjunta continua desligada.

Requisito adicional Android A8: fluxo reproduzível de APK no emulador macOS;
[guia local](../ANDROID.md), T10 do [plano](ANDROID_V1_PLAN.md). Execução real e
evidência separadas do aceite físico.

## Android v1 — implementação local entregue (15/11/2026)

- [x] Design/plano em português, base clássica/touch confirmada.
- [x] Revisão documental: atestado ARM separado, histórico e gestos.
- [x] Conciliar revisão JEWEL apenas neste worktree.
- [x] T1–T8: código local de adaptadores, exportação, smoke, CI e publisher.
- [x] T9 local: agregado103partidas/92.682checks/194Python; faixa final22suítes/3370checks,98CItests/2pixels, sem falhas.
- [x] T10/A8: prepare/build/boot/open/check reais no macOS, AVDARM64/API36, candidatoUI e diagnóstico48/66/22/UI3 PASS.
- [x] Revisões independentes, relatório/SHA/capturas e limites em [validação local](../android-v1/local-validation.md); guia em [ANDROID.md](../ANDROID.md).
- [ ] T9 externo: CI PR/fork/main/API24/x86, secrets/chave/required checks/ambiente; sem autorização de implantação remota.
- [ ] Aceite físico ARM64 do APK exato, partidas completas por toque, multitouch/áudio/insets/desempenho e update com assinatura persistente.
- Redesign futuro já na [issue #55](https://github.com/guichafy/gunbound-recomp/issues/55).

## Seguimento autorizado — envio e integração remota (14/11/2026)

Pedido posterior do usuário autoriza enviar a branch, abrir o PR e fazer o
merge após os quatro checks obrigatórios, sem bypass; acompanhar mainCI e a
publicação automática existente. Isso substitui somente o limite local da
entrega acima. Validação local permanece a registrada, sem mudanças novas
no runtime e sem exportação manual. Resultado remoto será registrado à parte.

## Revisão JEWEL — placar e integração local (14/11/2026)

- [x] Reproduzir o defeito GPU e conferir ambas as janelas originais da referência.
- [x] Corrigir painéis no footer, variantesAB/BA, centena e contador superior separado.
- [x] Bloquear input sobre o placar e preservar SOLO/navegação/resultado.
- [x] Rever contratos do modo e executar agregado103partidas:92.293checks/177Python,0falhas.
- [x] GPU24cenários/792checks/720pausas exatas/24retomadas, galeria inspecionada.
- [x] Integrar localmente no projeto salvo, preservar arquivo alheio e conferir981checks no destino.
- [ ] Aceite visual humano/escuta/input físicos (não realizados; não bloqueiam a entrega local solicitada).

Contrato, causa, fontes, metadados e limites: JEWEL_HUD_REVIEW.md e
../jewel-hud-review/validation.json. Sem exportação nem operações remotas.

## JEWEL × mapas — integração atual

- [x] Rebase mapasPR52/e2e6da50 preservando mapa/modo/loading e inventários.
- [x] Modelo4504/0, cena1395/0 eGPU22lados/682assertivas/660pausa/22retomadas.
- [x] Agregado1059,496s/398parses/137suítes/91.779checks/177Python/103partidas/62%.
- [x] SmokeJEWEL do pacote RED1→GREEN203/0, complementar aos48+66 casos prévios.
- [x] Rebase finalPR53/f1bfba90; faixa afetada6465/0 e PCK48+66+JEWEL22/UI PASS.
- [ ] Quatro checks do head integrado, PR51 pronto e merge por rebase protegido.
- [ ] CI main e publicação automática existentes, sem release manual extra.
- Liberação final de integração recebida; nenhuma nova permissão de rotina pendente.

## Implementação JEWEL — REQ-JEWEL-46 (13/11/2026)

- [x] Contratos PE de dano/contato, ciclo de vida, turnos/respawn e auxiliares.
- [x] Entidades, física/apoio, resistência/autoria, pontos e objetivo no passo comum.
- [x] Snapshot privado e CPU por resultado completo, incluindo bunge tardio.
- [x] Sala SOLO/JEWEL, loading, HUD por time, arte/EPA/luz/som e resultado idempotente.
- [x] 48 tiros em execução/previsão, itens, JD/Lightning/Raon e regressões dirigidas.
- [x] Revisão independente e correção dos P2; GPU210quadros/271checks/pausa30.
- [x] Harness final606,981s/385parses/129suítes/62.933checks/165Python/37partidas/62%.
- [x] Commit63b4be53 enviado; [PR51](https://github.com/guichafy/gunbound-recomp/pull/51) de implementação aberto em rascunho.
- [x] CheckoutCI inclui as três fixtures; regressão RED3→GREEN3, Python166/0/62%.
- [ ] Confirmar os quatro checks remotos após o fix de checkout do PR51.
- [ ] Após liberação da fila: rebase na integração dos mapas, matriz JEWEL×mapas,
  quatro checks remotos e merge protegido. Sem publicação manual extra.
- Limites e pontes mantidas: [JEWEL_IMPLEMENTATION.md](JEWEL_IMPLEMENTATION.md).

## Seguimento dos mapas — navegação de Random e guia (13/11/2026)

REQ-MAPS-45.3, branch `codex/maps-random-navigation-followup`, base `e2e6da50`.
Correção limitada à seta anterior de Random: entra no último lado disponível,
sem pular Meta Mine B. Próxima entra no primeiro; ciclo fixo preservado.
Passos2/3 de JOGAR.md agora descrevem mapa/lado escolhidos e Random resolvido
no START. Regressão dirigida reproduziu333checks/1falha antes da correção.
Sem mudança de física, recursos, perfil ou JEWEL; validação local de cena,
sem repetir GPU/partidas completas. CI obrigatório intacto. Cena333/0 após RED333/1; sala172/0, total505checks
locais, sem ERROR/SCRIPT ERROR/leaks. Avisos do teste de imagem bruta da
sala são anteriores e restritos à fixture. GPU e partidas não repetidas.
Resolve os dois menores adiados no PR52; commit/PR/checks/merge a seguir.

## Implementação dos mapas clássicos — REQ-MAPS-45 / ADR-MAPS-45 (13/11/2026)

Pedido atual autoriza implementar e integrar os mapas; substitui o limite de
pesquisa do PR47. Branch `codex/classic-maps-implementation`, base `a10ebf26`.
22 lados compartilham11mundos por consumo nativo comprovado. Sala seleciona
família/lado ou Random; contexto único alimenta loading, Match e CPU.
MiramoA permanece padrão e conserva os dois sorteios legados. Novos spawns
por faixas jglim são adaptação offline1×1; oito préviasB usam fallbackA
explicitamente identificado. Efeitos numerados opcionais ficam desativados:
o prefixo usado pelo carregador normal está vazio no PE pinado.
Contrato/evidência/validação em [CLASSIC_MAPS_IMPLEMENTATION.md](CLASSIC_MAPS_IMPLEMENTATION.md).
Integração de mapas precede JEWEL, com quatro checks obrigatórios sem bypass.
Revisão independente corrigiu spawn enterrado e rótuloCave com RED→GREEN.
Harness final:381parses/125suítes/83.688checks/171Python semskips/73partidas,
544,924s, semfalhas. GPU pós-revisão22lados/88PNG/660quadros pausados
idênticos e22retomadas,1920×1080. Pacote macOS universal/assinaturaestrita/ZIPextraído:48+66tiros e smokePASS;
override ausenteROOT/PCK, manifestSHA registrado. Release oficial peloCI;
sem escuta/aceite visual humano ou clienteWindows inteiro executado.

## Patente na batalha — issue #43 / ADR-166 (12/11/2026)

- [x] BancoGhidra próprio/PEpinado; consumidores/ASM/ordem/âncoras/XFSpivôs conferidos.
- [x] Patente atribuída/CPUChick no HUD, rank2original no mundo e fila; cache de recursos.
- [x] RegressãoRED3→GREEN73/0, códigos−4..20, nome20caracteres, ambos os times/ordens.
- [x] GPU2×1920×1080+1280×800 e375+375pixels idênticos ao PNGfonte.
- [x] Revisão independente sem achados; SPEC/DESIGN/ADR/contrato/HANDOFF.
- [x] Integral401,293s/369parses/119suítes/61.163checks/160Python/29partidas/62%; Ruff/diffOK.
- Aceite humano/clienteWindows inteiro pendentes; som/input não alterados nem verificados.
- PR/rebase autorizados; resultado de integração e checks é devolvido nesta tarefa.

## Planejamento dos mapas — issue #45 (12/11/2026)

- [x] Pesquisa em worktree própria `bb36/DemoGame`, branch `codex/issue-45-classic-maps-plan`.
- [x] Inventário22registros/11famílias,14IMG/LND,11partículasA,15load_stage; hashes e spawns auxiliares fixados.
- [x] BancoGhidra próprio, consulta final3funções/5dados ok=true; lacunasB/consumidores declaradas.
- [x] [Plano por etapas](CLASSIC_MAPS_PLAN.md), contratos M45-1..6, aceites por variante, sem runtime/arte/perfil alterados.
- [x] Regeneração idêntica, helper compilado, hash divergente rejeitado, links/diff conferidos; revisão independente corrigiu atlas MetaMine38/41.
- [ ] Implementar etapas1–7 somente com autorização posterior; B sem prova não é alias automático.
- [ ] Integração documental na posição2: confirmar merge do emblema#43, rebasear/validar e integrar por PR/checks protegidos. Ordem de13/11: #43 → #45 → #46 → #44; piloto B não é dependência.
- [x] PR49/emblema confirmado merged=true; rebase na main406a426d, conflitos SDD preservam ambas as entregas; validação documental repetida.
- [ ] Aguardar quatro checks obrigatórios no head atualizado do PR47 e integrar por rebase, sem bypass; devolver SHA remoto para liberar JEWEL.
- [x] Push/PR liberados por confirmação direta do usuário nesta conversa; [PR47](https://github.com/guichafy/gunbound-recomp/pull/47) aberto, sem merge. Rejeições anteriores preservadas como histórico no HANDOFF.

## JEWEL — pesquisa e plano, issue #46 (12/11/2026)

- [x] Ler SDD/skill, localizar issue e separar modo/capacidade/terminologia.
- [x] Ghidra headless em banco próprio; seleção, criação, contato, dano,
  pontos, término, apresentação e dependências cliente/servidor localizados.
- [x] Fixar PE/XFS/DAT/commitservidor, extratos e limites de análise;
  oráculo estático de pontos/limite extraído doPE eSHAdivergente rejeitado.
- [x] Plano por gates com REQs/ADR, arquitetura, fixtures e validação em
  [JEWEL_ISSUE_46.md](JEWEL_ISSUE_46.md); nenhuma mudança de runtime.
- [ ] Futura implementação: primeiro fechar dano/ABI, spawn/turnos, mortes
  de piloto, autoria e interações por família; depois entidades/objetivo,
  CPU, sala/HUD/áudio e regressão integral. Requer nova solicitação.
- [ ] Merge após liberação explícita, atualização/rebase e checks; sem release
  manual. Emenda13/11: JEWEL antecede pilotoB/#44, substituindo a posição4
  original. Conferir emblema/mapas e main antes da liberação.
- [x] Push aprovado em13/11; [PR #50](https://github.com/guichafy/gunbound-recomp/pull/50)
  aberto em rascunho. Rejeições anteriores resolvidas, sem merge.
- [x] Posição3 liberada após PR49/PR47; rebase na main7f3116ee e preservação
  integral das seções emblema/mapas. Delta exclusivamente documental.

## Piloto B na sala — issue #44 / ADR-167 (12/11/2026)

- [x] Reproduzir contexto/raster divergente e confirmar consumidor Thor em Ghidra próprio.
- [x] Fornecer defaults da CPU a B na sala/loading; preservar A/roster/pivôs/equipamentos.
- [x] Regressão16mobiles+Random,2gêneros,2telas: RED410/136→GREEN410/0.
- [x] GPU24pares iguais/Aintacto;12loading reais+12batalhas; revisão sem achados.
- [x] 369parses/119suítesGodot/61.500checks/29partidas; repetir160Python após bootstrap, cobertura62%; Ruff/diff.
- [x] Registrar resultados compostos, crash de sondagem descartado e limites em ROOM_RIDER_ISSUE_44.md.
- [x] Commit local da implementação: a9f264ad, codex/fix-room-rider-44.
- [x] Após aprovação direta do usuário, push executado e PR #48 aberto (cabeça inicial498b5786; implementaçãoa9f264ad).
- [ ] Acompanhar CI remota de #48; sem auto-merge antecipado.
- [x] Posição4 liberada após confirmar PR49/47/50 merged; rebase na main0f4a6a14, conflitos SDD/harness preservam todas as entregas.
- [x] Recaptura pós-rebase24/24; P2 de playback inicial corrigido só na fixture, final sem leaks.
- [x] Gates locais pós-rebase:371parses/120suítes/61.573checks/160Python/29partidas/62%, exit0; GPU/revisão/Ruff/diff aprovados.
- [ ] Quatro checks do head rebaseado, integrar PR48 por rebase sem bypass e acompanhar CI main.
- [ ] Aceite visual humano; sem reexportação local/clienteWindows/input/escuta nesta entrega.

Fila atual (pedido posterior “Piloto B depois do JEWEL”):
1#43emblema→2#45planoMapas→3#46pesquisaJEWEL→4#44pilotoB.
Quatro worktrees em paralelo; merges sequenciais. As quatro entregas têm
commit/push/PR autorizados; #45/#46 seguem somente pesquisa/plano, sem runtime.


## Luzes de projéteis — issue #32 / ADR-165 (11/11/2026)

- [x] Worktree própria na main2f622d85, bootstrap pinado, Ghidra7consultas aprovadas.
- [x] Inventário por consumidor/vtable; corpo alfa→luz aditiva nos seis candidatos comprovados.
- [x] FixturePE/XFS independente e regenerável, PE divergente rejeitado; RED332→GREEN910/0.
- [x] Rastros/EPA/pivôs/smooth4×/física preservados; passes limpos por view e RIDs descartados.
- [x] GPU722framesFullHD/200impactos,60pausaRGBAidênticos,72paresvazios,12paresunlitexatos.
- [x] PacoteZIPmacOS local universal assinado, extraído e smoke48tiros/UI aprovado.
- [x] Revisão independente sem achados após P2 da capturaArmor; SPEC/ADR/plano/MOBILES.
- [x] Harness estável358,979s/367parses/118suítes/61090checks/160Python/29partidas/62%.
- [ ] PR/quatro gates/rebase merge/mainCI/release automática.


## Sondagem Raon — issue #31 / ADR-164 (11/11/2026)

- [x] Worktree própria na main33c3c7a7, bootstrap pinado e Ghidra2consultas.
- [x] Contrato y−15/y−30/y+1 e flags fechado no PE, sem alcance30 inventado.
- [x] Oráculo46cenários, RED88falhas→GREEN787/0, regeneração independente idêntica.
- [x] Consumo1px sem ampliar contato de projétil; snapshot/crateras/pausa preservados.
- [x] Harness365parses/117suítes/60180checks/160Python/29partidas, cobertura62%.
- [x] GPU330framesFullHD/30buffers pausa idênticos/retomada; pacote assinado e smoke48tiros/UI.
- [x] Revisão independente sem achados; SPEC/ADR/plano/MOBILES/HANDOFF e Ruff/diff.
- [ ] PR, quatro gates, rebase merge e CI/release automática; devolver SHAs à orquestração.


## Trico T2/SS — issue #30 / ADR-163 (11/11/2026)

- [x] Basea9a89fd9/worktree própria, bootstrap e Ghidra12consultas antes do porte.
- [x] OráculoPE/DAT, estado T2 por componente e SS sem blast inicial/ações2..16/fim21.
- [x] Centro/publicado/contato/bordas; máscaras climáticas e Raon/Turtle preservados.
- [x] TDD T2/SS/bordas, snapshot, relógios, itens e Gold;4043+394checks/0.
- [x] Revisão independente, AL/EAX corrigido e raster/bordas reexecutados no PE.
- [x] Harness364parses/116suítes/59385checks/160Python/29partidas, zero falhas.
- [x] GPU421frames/FullHD, lados/vento/rampa/SS;30pausas fullRGBA idênticas.
- [x] ZIPmacOS local universal assinado; smoke48tiros/UI/Ice/Trico aprovado.
- [x] SPEC/ADR/contrato/MOBILES/HANDOFF atualizados; Ruff/diff aprovados.
- [x] Teardown mapa/timing aguarda WeakRefs; PR37 e mainmacOS59387checks/0.
- [x] PR37 rebase integrado74401ca1; quatro gates aprovados em ambas plataformas.
- [x] Diagnóstico de dois timeoutsPython900s na mainWindows; coletor restrito à automação, todos160testes/guards mantidos; regressãoRED2→GREEN12.
- [ ] Validar CI do ajuste de coleta e release automática; publish anterior bloqueado.
- [ ] Operação remota autorizada: commit/push/PR/quatro gates/rebase merge/CI/release;
  resultados exatos devolvidos à orquestração, sem publicação manual adicional.
- [ ] Aceite visual/escuta/input humanos; clienteWindows completo não executado.


## Efeitos Ice — issue #29 / ADR-162 (11/11/2026)

- [x] Basea525728f, bootstrap/venv próprios, Ghidra e matriz antes do código.
- [x] Contratos separados T2/SS, limites/filtros/duração/escudo/HP; perfil intacto.
- [x] FixturesPE e regressão12/10→300/0; estado profundo na previsão/CPU.
- [x] PoseEPA original, captura451quadros/68impactos/30pausasRGBA idênticas.
- [x] Revisão independente aprovada após fechar P2 do gerador de evidência.
- [x] Harness360parses/114suítes/54937checks/160Python/29partidas, zero falhas.
- [x] Ruff/diff; pacoteQA universal assinado e smoke48tiros+UI+Ice no ZIP extraído.
- [ ] Operação remota autorizada: commit/push/PR/quatro gates/rebase merge/CI/release;
  resultado exato devolvido à orquestração, sem publicação manual adicional.
- [ ] Aceite visual/escuta/input humanos; clienteWindows inteiro não executado.

Registro: ICE_EFFECTS_ISSUE_29.md. Nenhuma pendência técnica de implementação.

## Combate Bigfoot — issue #28 / ADR-161 (11/11/2026)

- [x] Base035d8e17, bootstrap pinado e Ghidra próprio; contrato antes do código.
- [x] Emissão nativa, inicialização4/6/8, contato/dano/cratera e anexos.
- [x] OráculosPE e LUT independentes; RED998→GREEN2905/0.
- [x] Itens/Gold/climas/snapshots/deltas e EPA/arte/smoothing preservados.
- [x] Revisão independente; P2 de theta corrigido com regressão RED2→GREEN.
- [x] Harness357parses/113suítes/54.633checks/157Python/29partidas/zero falhas.
- [x] Diagnóstico de custo/contato/CPU, gateBigfoot24/0 e orçamentoCI por partida; regressão runner12/0.
- [x] Smoke234/0; GPU903quadros/1920×1080/90pausasRGBA idênticas.
- [ ] Aceite humano visual/escuta/input e execução do clienteWindows inteiro.
- [ ] PR/rebase merge e CI/release automática: acompanhar no retorno da sessão.


## Armor T2 — issue #27 / ADR-160 (11/11/2026)

- [x] Basebb5486d5, entradas pinadas, Ghidra próprio, consumidores e contrato.
- [x] OráculoPE independente, RED16checks/4falhas→GREEN179/0.
- [x] Um shell, duas fases, seis reduçõesIDIV, cratera intermediária e clocks.
- [x] Snapshots/itens/anexos/Gold/bordas/real×previsão; T1/SS preservados.
- [x] Harness112suítesGodot/51714checks/156Python/29partidas/zero falhas.
- [x] Smoke de pacote225/0 exige os dois contatos e identidade no Miramo.
- [x] GPU241quadros/1920×1080 e30pausasRGBA idênticas na fase1; revisão independente.
- [ ] Aceite humano visual/escuta/input e execução do clienteWindows completo.
- [ ] IntegraçãoPR e CI/release remotas: acompanhar e registrar no retorno da sessão.


## Clima global sem Mage — issue #26 / ADR-159 (11/11/2026)

- [x] Fixar base43ba5162 e entradas pinadas; Ghidra próprio confirma14VAs finais.
- [x] Matriz, especificação e plano antes do runtime; sem regra inventada.
- [x] Regressão roster320falhas→2976/0;16mobiles, lados, modos, mundos e fronteiras.
- [x] Calendário/Miramo/Thor globais; máscara separada da seleção de contato.
- [x] Sala original/todos/Random e nomes Moon/Eclipse;15/0 após RED8.
- [x] Moon elegível3/8%, Eclipse/Dual, Thor persistente, snapshot/RNG/terreno isolados.
- [x] Legado explicitamente separado,68assertivas preservadas.
- [x] Harness integral350parses/111suítes/51531checks/156Python/29partidas/0falhas.
- [x] GPU480+60quadros;60pausasRGBA idênticas; revisão independente aprovada.
- [ ] Aceite visual humano/escuta/input e execução do cliente Windows original.

Integração autorizada por PR/Rebase and merge e gates hospedados; sem versão
manual. Registro de comandos/logs/limites em `NATIVE_WEATHER_ISSUE_26.md` e
`docs/native-weather/validation.json`. Não ampliar a física dos outros mobiles
como consequência da troca global do calendário.


## Colisão de Grub/Boomer no build — ADR-158 (08/11/2026)

- [x] Conferir ZIP/assinatura da 0.22.0 e reproduzir com template release/PCK original.
- [x] Identificar máscara1px ausente em Grub/Boomer sem adversário Mage/Lightning/Aduka.
- [x] Regressão vermelha107falhas; centralizar inventário/preparo antes da CPU.
- [x] Inicialização, reinício, terreno real/procedural e cópias:477checks/0.
- [x] Smoke real dos48tiros + UI:230checks/0; gatePython12testes/0.
- [x] Mesmo executávelrelease confirma T1 em voo e T2/SS ricocheteando na plataforma.
- [x] ZIP local extraído/aprovado, universal e assinado; revisão sem achados.
- [x] Harness integral:348parses,109suítes/48.540checks,29partidas,156Python/0falhas.
- [ ] Aceite visual/manual e eventual envio/publicação por novo pedido.

Registro: `BUILD_COLLISION_AUDIT.md`. Release0.22.0 pública permanece intacta;
artefatos locais preservam versão0.20.5 do checkout. Sem commit/push.

## PR24 — runner macOS — REQ-52 / emenda ADR-151 (08/11/2026)

- [x] Identificar anotação do cancelamento: imagem macos-14 sem suporte.
- [x] Migrar matriz para macos-15, substituto oficial com versão explícita.
- [x] Validar47 testes de automação, Ruff, actionlint e diff localmente.
- [x] Preparar correção para commit/push ao PR24, autorizado pelo usuário.
- [ ] Conferir aprovação da CI hospedada na nova revisão do PR24.

Resultado e limites em HANDOFF.md; sem mudança no jogo ou exportação local.

## Peças offline e gêneros juntos — ADR-157 (08/11/2026)

- [x] Conceder as67 peças auditadas sem alterar disponibilidade/preços nativos.
- [x] Listar ambos os gêneros e inventário misto, sem duplicar compartilhados.
- [x] Seleção/prévia/compra temporárias; vestir com troca de gênero e rollback.
- [x] Preservar seleção após reordenação, conjuntos e progresso existente.
- [x] Teste novo1195/0; rodada final5819checksGodot+14Python sem falhas.
- [x] Conferir capturas de loja, sala/loading/batalha e revisão independente.

Contrato/resultados/limites: `AVATAR_OFFLINE_ACCESS.md`. Sem exportação ou
publicação; aceite visual/uso manual não substituídos por testes automáticos.

## Auditoria de avatares — REQ-46/47 (08/11/2026)

- [x] Criar worktree isolada e fixar hashes do TestClient em GunboundClassic.
- [x] Conferir todos os DATs, registros, camadas, retratos e PNGs do porte.
- [x] Ghidra: confirmar disponibilidade, listagem dos gêneros e caminho da loja.
- [x] Registrar 67 peças não padrão já migradas mas fora de venda, nove lacunas da fonte e ff00001 sem DAT.
- [x] Gerar inventário/galerias e auditoria reproduzível; 10.466 quadros/534 retratos sem divergências.
- [x] 14 testes Python e 3.924 checks Godot/zero falhas; sem mudar runtime/perfil.

Resultado e limites: `AVATAR_CATALOG_AUDIT.md`. Não há migração de peça
pendente identificada neste TestClient; eventual acesso offline ou lista
mista de gêneros constitui mudança futura, não parte desta investigação.

## Revisão Nak/clima/tornado — ADR-156 e emenda ADR-154 (08/11/2026)

- [x] Luz do casco `tank3l` do Nak (carga do T2) importada e somada por view.
- [x] SS do Nak: luz `bullet3pl` somada, rumo e espelho vertical de `0x488880`.
- [x] Tornado nativo para todos os tiros, sem relançamento; testes reescritos com esperados à mão.
- [x] Clima/itens: filhos do Dragon sem eletricidade/Thor herdados; Teleport sem faíscas.
- [x] Harness completo e integração na main local.
- [ ] Aceite visual e escuta do usuário.

## Emenda: Settings no lobby — REQ-55 / ADR-155 (08/11/2026)

- [x] Mover Settings para antes de Ranking desabilitado no lobby; remover acesso da sala.
- [x] Modal com Salvar/Cancelar/ESC no lobby, prévia e falhas restauráveis.
- [x] Atualizar nome/idioma preservando histórico e rascunho de chat; Create herda opções.
- [x] Clique real e regressão: 18 suítes/1.582 checks sem falhas; captura GPU conferida.
- [ ] Aceite visual do usuário; aplicativo não reexportado.


## Idiomas e Settings — REQ-55 / ADR-155 (08/11/2026)

- [x] Executar na main local, preservando alterações preexistentes.
- [x] Inglês padrão/português selecionável e persistente, catálogo central e formatação traduzida.
- [x] Modal Settings escalável na sala: treino, idioma, áudio, mira, câmera e fundo.
- [x] Prévia, Cancelar/ESC, persistência e erros de gravação com edição preservada.
- [x] Apelidos/chat e regras/arte preservados; menu de batalha continua nativo.
- [x] Testes i18n/persistência e revisão independente; correções dos tooltips e placeholder cobertas.
- [x] Capturas GPU EN/PT em 1280×800 e PT em 960×600, inspecionadas.
- [x] Regressão ampla e repetição final das 18 suítes afetadas: 2.085/0; detalhes no HANDOFF.
- [ ] Aceite visual humano e escuta das preferências de áudio.
- [ ] Textos incorporados às imagens, adiados explicitamente pelo usuário.
- [ ] Reexportar o aplicativo somente quando solicitado.

Contrato e resultados: `I18N_SETTINGS.md` e `HANDOFF.md`.

## Tiros do Nak, Dragon e Knight — REQ-54 / ADR-154 (07/11/2026)

- [x] Provar no PE a ordem/mistura corpo → luz aditiva (`0x458690`, `0x4c3020`) e corrigir o Nak T1/T2.
- [x] Dragon: emissão do MainAction `0x46d070`, rastro de faíscas e cinco filhos do SS.
- [x] Knight: guia → Ion → leques 3/5 e chuva de 8, sprites do Ion/filho importados.
- [x] Testes `test_dragon_shots`, `test_knight_shots`, `test_nak`; captura `capture_mobile_shots.gd`.
- [x] Harness completo com as 29 partidas.
- [ ] Aceite visual do usuário (Nak, Dragon, Knight) e escuta.
- [ ] Levar a luz aditiva aos demais mobiles clássicos, se o usuário pedir.
- [ ] Contato `0x455cc0`, altura −400 do Ion e som do filho do Knight, se o porte continuar.
- [ ] Reexportar o aplicativo quando a entrega for publicada.

## Issue #7 — música por tela — REQ-53 / ADR-153 (07/11/2026)

- [x] TOC do `sound.xfs` e strings do PE: `channel`, `ready`, `stage%d`, `sudden`, `title`, `logo*`; nenhuma faixa de resultado.
- [x] 24 chamadas de `0x4eea30` classificadas (Ghidra `builds/music-ev1`/`music-ev2` `ok=true` + `objdump`): lobby/loja `channel`, sala `ready`, batalha `stage%d` de `byte % 11`.
- [x] `sound.request_music`/`battle_music`: faixa por tela, sem reinício da mesma faixa, repetição ao fim, BGM 0/mudo silenciam e guardam o pedido.
- [x] Lobby, loja, sala, loading, batalha, resultado (vitória, derrota, empate) e OK/QUIT pedem a faixa do contrato; Miramo com `client_stage` 1.
- [x] Resultado mantém a faixa de batalha, por escolha do usuário de seguir o cliente.
- [x] Suíte `test_music_screens` (55/0) registrada no harness; `test_client_audio` e `test_hud` atualizados.
- [ ] Escuta humana das três telas e da repetição; cliente Windows não executado.
- [ ] Reexportar o app só se uma entrega empacotada for pedida.

## Gravidade durante tiros — ADR-152 (07/11/2026)

- [x] Worktree/branch `codex/gravity-during-shots`, base validada e reprodução54/44.
- [x] Acomodação no tick comum após impactos/efeitos, execução e previsão iguais.
- [x] Emissões pendentes acompanham o dono; red65/2 e green65/0.
- [x] Regressão final68/0 e revisão independente sem achados pendentes.
- [x] Harness completo:46.113checks Godot,29partidas,152Python/zero skips,
  329parses/zero falhas; cobertura automação Python62%.
- [x] GPU180quadros FullHD, ambos sentidos, pausa30idêntica e retomada.
- [x] Integrar à main local por solicitação posterior; base atualizada validada:
  46.124checks/29partidas/152Python/330parses, zero falhas; confirmação na main68/0.
- [ ] Aceite visual do usuário; pacote atualizado somente se solicitado.

Contrato, validação e limites: `GRAVITY_DURING_SHOTS.md`. Main integrada localmente;
worktree preservada, sem push ou publicação.

## Consolidação Dependabot — REQ-52 / ADR-151 (28/10/2026)

- [x] Branch local codex/dependabot-security-quality sobre main044e1b81, worktree separado.
- [x] Consolidar os sete PRs12–18, preservando pins SHA e gates da pipeline.
- [x] Validar Python3.13,47testes de automação,Ruff,actionlint e pip check.
- [x] Auditar antes/depois:76registros/58IDs do Pillow antigo para zero nos quatro pins.
- [x] Harness completo:327 parses,101suítes/46.117checks,29partidas,152Python;zero falhas/skips.
- [x] Cobertura Python CI acima do piso40%,relatórios e revisão independente sem achados.
- [x] Registrar limitações:alertas remotos desabilitados,Code Scanning sem análise.
- [ ] Enviar branch, abrir PR consolidado e acompanhar checks/actions/pacotes hospedados (autorizado na etapa posterior).

Plano e evidências: DEPENDABOT_CONSOLIDATION.md. PRs originais permanecem abertos;
nenhum push,merge ou release. Alteração local preexistente de project.godot preservada.

## Desempenho CI no PR20 — REQ-52 / emenda ADR-151 (28/10/2026)

- [x] Grupos determinísticos das13+16 partidas, com inventário exato e modo sem filtros preservado.
- [x] Pool limitado: Python/cobertura paralelos ao Godot, cenas sequenciais, perfis/logs isolados.
- [x] Tempos por comando e teste Python, cobertura nova por execução e mesmos gates/relatórios.
- [x] Main mantém fila max literal; jobs PR correspondentes substituídos por etapa/plataforma.
- [x] TDD de partição/runner/workflow e integração real com engine substituída; revisão independente tratada.
- [x] Harness final:327 parses,101 suítes/46.116 checks/29partidas/151Python, zero falhas; cobertura62%.
- [x] Execução sem grupos:29/29 linhas de resultado idênticas (abertura/disparos/vencedor/HP), zero falhas.
- [ ] Medir tempo hospedado da nova execução em macOS/Windows.
- [ ] Atualizar a branch do PR20 e conferir checks nativos; sem merge/release nesta tarefa.

Plano/evidência: CI_SPEEDUP.md. Nomes dos quatro checks protegidos preservados.

## Proteção main e anexos públicos — REQ-52 / emenda ADR-151 (28/10/2026)

- [x] Nova branch da main atualizada por pull --ff-only.
- [x] Aplicar e reler proteção: PR, main atualizada, quatro checks da app15368,
  administradores, histórico linear, bloqueio de force push/exclusão e só rebase.
- [x] Versionar política administrativa sem dar permissões de administração à CI.
- [x] Próximas releases: dois ZIPs + SHA256SUMS; validar seis inputs e preservar
  manifestos/hashes individuais nos artifacts, com falha/retry e layout legado.
- [x] PR calcula versão pelos commits reais e rejeita mensagens inválidas antes
  do rebase, mantendo validação de título convencional.
- [x] 39 testes de automação, Ruff/actionlint e regressões red/green de publicação/versão.
- [x] Suíte Python completa: 144 testes, zero falhas/skips; revisão independente
  aprovada, branch e documentação preparadas para entrega por PR.
- [ ] Conferir os checks hospedados da nova revisão; sem merge/publicação desta branch.

## CI/CD desktop — REQ-52 / ADR-151 (28/10/2026)

- [x] Implementar workflow PR/main com fila, versão convencional, lint e testes de automação.
- [x] Preparar editor/templates/TestClient pinados e fixtures para checkout limpo.
- [x] Runner nativo macOS/Windows, harness completo/29partidas, cobertura Python e resultados Godot separados.
- [x] Preset/exportador Windows x86_64; ZIPs, avisos legais, manifestos e checksums; smoke nativo com perfil isolado.
- [x] Publicação por draft e tag-reserva, retry idempotente e validação de SHA/arquivos.
- [x] Smoke real macOS universal: lobby/sala/loja, perfil temporário, codesign e arquitetura.
- [x] Diagnosticar falha Windows hospedada e fixar JSON/sidecars UTF-8/LF, com regressão que reproduz CRLF também no macOS/Linux.
- [x] Jobs hospedados macOS/Windows e publicação aprovados na main40752719203:
  100suítes/45.935checks/29partidas/139Python por SO; v0.21.0 publicada e conferida.
  Windows validado no runner, sem alegação de execução Windows local.
- [ ] Cobertura de linhas GDScript: sem instrumentação nesta entrega; relatório Python não mede o jogo.

## English repository presentation — 2026-10-28

- [x] Translate the public description and complete root README into English.
- [x] Preserve existing links, technical scope and validation limits; translate image alt text.
- [x] Check rendered Markdown and saved content in the browser; record the work in HANDOFF.
- Documentation only: no harness run, behavior change, version bump or export.

## Apresentação do repositório GitHub — 28/10/2026

- [x] Preencher descrição e dez tópicos pela interface do GitHub.
- [x] Corrigir README: código público/builds locais, validações por mudança e status de Grub/Boomer.
- [x] Acrescentar requisitos, clone, orientação de issues/PRs e referências/atribuições.
- [x] Conferir prévia renderizada e conteúdo salvo no navegador; registrar limites no HANDOFF.
- Sem mudança de comportamento, nova execução do harness, versão ou exportação.

## Issue #8 — Grub pelo cliente — REQ-51 / ADR-150 (28/10/2026)

- [x] Ghidra 12.2 headless: 5 execuções, manifestos `ok=true` (a 1ª, do issue, `ok=false` por `0x488780`; refeita com `--seed-known-entries`).
- [x] ABI das células protegidas, MainAction, spawner, varredura, tick, normal `0x4a1740`, explosão (`GRUB_CLIENT_FIX.md`).
- [x] Emulador x86 (Unicorn) executa as rotinas do PE: fixtures `grub_{emission,surface,flight}_native.json`, regeneradas byte a byte.
- [x] Emissão: S1/SS θ+2; S2 com 4 corpos (θ +1/0/−1/−2, força +5/0/−5/−10): 230 checks.
- [x] `grub_surface.gd` (720 consultas) e `grub_flight.gd` (160 voos, 15.690 checks): ricochete, módulo constante, detonação em 44/40, SS que atravessa e fere por quadro, saída do mapa.
- [x] Dano e cratera da linha type 12 (`grub_combat.gd`); cratera idêntica ao PE (738 px).
- [x] Arte/EPA/sons conferidos no XFS (`test_grub_assets.py`); sem rastro (ADR-120, emenda da ADR-150) e com espelho do SS.
- [x] Execução = previsão para T1, S2 e SS (`test_grub_model`).
- [x] Sem cura por turno. A Lua cura 8% da vida (flags de defesa, bit 2). O número plano 35 saiu. Caixa de movimento 28×24.
- [x] Clima no S2/SS pelas varreduras `0x49e650`/`0x4857f0` e ramo do tornado do tick (emenda 2 da ADR-150). O T1 usa o mesmo amostrador de `0x455cc0`.
- [x] Luz do casco por view: sala/loading com `tank13l` e sem acúmulo após a partida; prova GPU de recorte idêntico.
- [x] Atributos do dono: cada spawn é um corpo, divisor 1 de `0x41da80` (3×Attack e Dig/2). Contato do T1 é `0x455cc0`.
- [x] Critérios da issue #8 fechados no código e nos testes. Cliente Windows e escuta humana não foram repetidos; a boca do tiro segue o `muzzle()` genérico.

- [ ] Boomer: fechar conversão de origem/apoio e pose ao vento; investigar a ordem global do RNG entre quadros, demais consumidores da flag +0x8ba8 e uso efetivo das sequências EPA; validar apresentação e outros sons. A recepção 0xc300 pelo laço principal precede os passos da cena na mesma thread, enquanto o Change Wind temporizado ocorre após o passo de objetos; o produtor de verdadeiro foi localizado e o sorteio `emotion1` do tipo 0 não é o caso do Boomer tipo 5. Alinhamento por três amostras/LUT foi portado (ADR-148) e o usuário considerou o apoio em repouso correto; uma roda levantada no recuo pertence ao quadro original. T2/impacto capturados no mixer soaram corretos ao usuário; limites e evidências em `BOOMER_ISSUE_9.md`. A issue #9 foi encerrada a pedido do usuário.

- [x] Boomer/RNG: identificar recodificação de inteiros protegidos (16 sorteios por chave não nula, inclusive após leitura válida) e mapear callbacks intermediários; grafo estático e limites em `BOOMER_ISSUE_9.md`.

## Relevo dos poços da sala — ADR-141

- [x] Investigar `ready_back.img` no PE com REA e comparar o quadro XFS.
- [x] Exibir o relevo nativo e manter as seis faixas vazias ocultas.
- [x] Testar sala, cliques, cena e loading: 685 checks, zero falhas.
- [x] Inspecionar captura GPU 1920×1080; nativo e HD com mesma geometria.
- [ ] Aceite visual do usuário e mouse físico.

## Issue #10 — sala 1×1

- [x] Ocultar seis faixas e poços de fundo conforme capacidade por time.
- [x] Verificar cliques nas áreas vazias, seleção e Random na suíte de sala.
- [x] Capturar sala GPU em 1920×1080 com arte nativa e suavizada.
- [x] Harness completo: 28.373 checks Godot, 29 partidas e suítes Python,
  zero falhas; parse aprovado.
- [ ] Aceite visual do usuário; mouse físico não exercitado.

Detalhes em `ROOM_REFERENCE_LAYOUT.md` e ADR-140. Sem nova versão ou exportação.

## Posição dos nomes e commit local da pré-partida — 27/10/2026

- [x] Esclarecer escopo: somente os nomes na prévia inferior, sem miniaturas de mobiles.
- [x] Ghidra: confirmar linha+18, margem do mapa18 e offset do nome+5; guardar extratos portáveis.
- [x] Corrigir a conversão para STAGE_ORIGIN e remover o ajuste extra20.
- [x] Testar11spawns e preservar menu clássico:10suítes/1.401checks/0.
- [x] Regenerar GPUFullHD18casos/72comparações/295passos, sem desaparecimentos.
- [x] Preparar snapshot das correções anteriores e dos nomes para o commit local autorizado.
- [ ] Aceite visual das posições atualizadas; sem execução do cliente Windows.

Sem exportação ou push. Evidências em`docs/match-loading`.

## Correção da pré-partida — REQ-49 / ADR-138 (27/10/2026)

- [x] Reproduzir a troca mapa/mobile, títulos indevidos e perda dos pilotos antes de corrigir.
- [x] Conservar imagem/título do mapa no painel central e cabeçalhos dos slots sem nomes de mobiles.
- [x] Compartilhar a composição completa da sala com o loading, incluindo equipamento e animação.
- [x] Manter Random resolvido uma vez, os mesmos spawns e espera mínima de 5 s.
- [x] 10 suítes dirigidas / 1.390 checks / zero falhas; parse aprovado; menu clássico 146/0.
- [x] GPU 1920×1080: 18 casos / 72 comparações idênticas; 295 passos sem desaparecimentos e transição após 5 s.
- [ ] Aceite visual do usuário nas novas capturas.

Registro: `LOADING_SCREEN.md`, PNGs/hashes em `docs/match-loading`.
Sem nova versão, exportação, commit ou push.

## Encerramento da partida — ADR-139 / REQ-50

- [x] Ghidra: recurso 9001 `result_back.img`, render `FUN_004c8890`, linha `FUN_004d0260`, OK na msg 0x4413.
- [x] Importador `import_xfs_result.py` e catálogo `assets/xfs/result` (58 quadros) no filtro de exportação.
- [x] `classic_result.gd`: painéis por time, linhas, P/G e OK; sem escurecer, HUD bloqueado.
- [x] `test_result_screen` (oráculo dos offsets nativos e cena) e `test_import_xfs_result` (decoder independente).
- [x] Captura GPU 1280×800: vitória, derrota, empate, OK hover/push; sobreposição com a referência do usuário sem desvio.
- [x] Harness completo `./scripts/check.sh`: 113 suítes, 28.338 checks Godot, 92 testes Python e 29 partidas, zero falhas/exit0.
- [x] Aceite visual do usuário nas capturas (27/10/2026).
- [ ] Destino nativo do OK (0x3f8) não localizado: OK volta à sala.

## Integração do PR #5 — loading ao Start da sala — ADR-138 / REQ-49

- [x] Merge da branch `cursor/match-loading-screen-ba1a` na `main` local; conflitos em SPEC/DESIGN/TASKS/HANDOFF/README/check.sh resolvidos mantendo os dois lados.
- [x] Renumerado de REQ-48/ADR-133 (colisão) para REQ-49/ADR-138.
- [x] `assets/classic/loading/catalog.json` incluído no filtro de exportação (faltava no PR).

## Menu clássico único durante a batalha — ADR-137

- [x] REA do loader/render/input/dispatch e dos setters de áudio originais.
- [x] Painel276×408 e OK/QUIT/X, sem distorção, labels sobrepostos ou PAUSA extra.
- [x] Unificar ESC/Options/P/show_pause; OK grava, X/ESC restauram, QUIT volta à sala.
- [x] Portar níveis e curva de atenuação; OFF corta efeitos ativos; preservar valores antigos.
- [x] Validar fallback nativo integral e pixels RLE por oráculo independente.
- [x] Revisão final semP1/P2 após corrigir scroll legado e piso/corte de áudio.
- [x] GPU360quadrosFullHD,3pausas/retomadas, input via viewport e fallback idêntico.
- [x] Recapturar README4telas/86quadrosT1/GIF/MP4.
- [x] Harness completo final:110suítes/28.279Godot/88Python/29partidas/0; manifesto.
- [ ] Aceite visual e escuta humanos.

Contrato em `BATTLE_OPTIONS_NATIVE.md`. Treino congela como adaptação;
Sniper/MIDI/3d não portados ficam desabilitados. Sem versão/app/commit/push.

## Fundo opaco do footer — ADR-136

- [x] Confirmar RGB565 retangular, spans e flush da camada3 via REA/ASM.
- [x] Reproduzir preto transparente com oráculo independente de palavras brutas.
- [x] Corrigir somente importação play_back, preservar decoder global e regras.
- [x] Regerar atlas/catálogo/imports;11 Python +1.195 checks dirigidos aprovados.
- [x] GPU480 quadrosFullHD,4 pausas/retomadas, fallback e probe35.200pixels.
- [x] Regenerar README4telas/86quadrosT1/GIF/MP4 com fundo corrigido.
- [x] Harness completo:109 suítes/28.157 checks Godot/86 Python/29 partidas, exit0; manifesto.
- [ ] Aceite visual do usuário.

Contrato em `FOOTER_BACKGROUND_NATIVE.md`. Sem versão/app/commit/push.

## MOVE no footer — ADR-135

- [x] Confirmar produtor/consumidor/estágios/pivôs/clip por Ghidra+ASM.
- [x] Extrair play_back[6] nativo; preservar compact5/fill8 e fallbacks.
- [x] Sobrepor MOVE à parte inferior da carga, dentro do footer.
- [x] Oráculos de geometria0/50/100 e transições; cenas e107suítes quick verdes.
- [x] GPU240quadrosFullHD, dois sentidos, pausa/retomada/soltura e fallbacks.
- [x] Prova independente do preenchimento na pausa e retomada;22PNGs.
- [x] Registrar contrato/manifesto e preservar evidências anteriores como histórico.
- [ ] Aceite visual do usuário nesta correção.

Cobertura combinada: 109 suítes/28.157 checks Godot/85 testes Python/29 partidas, zero falhas,
exit0 (`--quick` + duas suítes de partidas; manifesto). Sem regra/app/versão/commit/push novos. Registro
`MOVE_BAR_NATIVE.md`; evidência `docs/move-bar/verified-source.json`.

## Header/footer, cronômetro e vento — ADR-134

- [x] Substituir composição antiga por faixas nativas; fonte/pivô sem fit por peça.
- [x] Header Options/clima/Gold/itens/Skip; footer tiros/ângulo/modo/carga/MOVE.
- [x] Retângulos de input e câmera compartilham geometria; regras preservadas.
- [x] Cronômetro numfont original, segundos/décimos e limites30.0..0.0.
- [x] Vento moon.xtf+numfont, anel girado e WIND imóvel; força/direção físicas.
- [x] Fallback por grupo, bytesRGBA e pivôs originais; cliques reais pelo viewport.
- [x] GPU960quadros1920×1080,8pausas30idênticos/retomada e prova de direção.
- [x] README4telas+86quadrosT1/GIF/MP4 regenerados depois de cronômetro/vento.
- [x] Consolidar harness completo final29partidas e manifesto desta correção.
- [ ] Aceite visual do usuário sobre estas capturas; escuta não realizada.

Final: **109 suítes, 28.131 checks Godot, 85 testes Python e 29 partidas, zero falhas**; parse aprovado, exit0.
Manifesto `docs/battle-hud-layout/verified-source.json`.

Registro `HUD_CLIENT_LAYOUT.md`. ClienteWindows não executado. Sem versão,
exportação/app/ZIP, commit ou push. Alterações anteriores do Git preservadas.

## Assets de batalha do cliente — REQ-48 / ADR-133

- [x] Retomar/preservar o delta existente e inventariar consumidor/origem/equivalente.
- [x] Miramo mos.img/mos.lnd/pmos com alpha original e fallback de pixels idênticos.
- [x] HUD do cliente em composição adaptada, sem GPT; lacunas1× identificadas.
- [x] Clima/Thor/XTF/EPA nativos, preservando regras e adaptadores existentes.
- [x] Itens/beacon/chamas/ITEM LOCKED nativos; lacunas declaradas.
- [x] Música stage1..6 e turno local/adversário; áudio validado por payload.
- [x] Revisão independente: P2 de dígitos da fila corrigido e coberto por oráculo.
- [x] Consolidar harness completo29partidas, GPU final/pausa e capturas README.

Resultado final: 107 suítes, 27.945 checks Godot, 82 testes Python e 29 partidas, zero falhas. GPU720quadros/7casos/pausa30; README86quadros e4telasFullHD.
Evidência: `docs/client-assets/verified-source.json`.

Registro: `CLIENT_ASSETS_PORT.md` e relatórios por grupo. Sem versão/app,
commit/push. Escuta, cliente Windows executado e aceite humano são limites.

## Transição de partida — ADR-138 / REQ-49

- [x] Extrair `load_back` e `load_stage01` (Miramo + máscara) do `graphics.xfs`.
- [x] Start da sala espera 5 s, mostra o mobile resolvido e os spawns no mapa.
- [x] A batalha usa os mesmos mobiles e os mesmos pontos.
- [x] `test_match_loading` 21/0; captura 1280×800 em `docs/match-loading`.
- [ ] Aceite visual do usuário. Outros mapas e a espera real de rede ficam para quando existirem.

## Objetivo jglim e OpenBound fora do escopo — ADR-132

- [x] Objetivo jglim/multiplataforma/extensões em README, AGENTS, PORTE e skill.
- [x] Apagar gunbound-mobile-port; desanexar `~/Workspaces/Gunbound`; limpar agente/hook.
- [x] Limpar orientação vigente; registros antigos preservados como histórico.
- [x] Capturas GPU atuais do README (`tests/capture_readme.gd`, `docs/readme`).
- [ ] Remover `~/Workspaces/Gunbound` do `~/.codex/config.toml` (global, usuário).
- [ ] Substituir pelo cliente o que ainda vem de `assets/openbound/` e o HD do Miramo/HUD.

## README e documentação de entrada — 27/10/2026

- [x] README com visão, estado e TODOs; detalhe em `docs/PORTE.md`,
  `MOBILES.md`, `JOGAR.md`, `DESENVOLVIMENTO.md` e `HISTORICO.md`.
- [x] Links relativos conferidos. Só documentação, sem código/app/commit.
- [ ] Revisão do texto pelo usuário.

## Avatar Shop original — ADR-130

- [x] Fixar PE/XFS/captura; REA/Ghidra do card, preço e dígitos; matriz.
- [x] Extrair 171 frames (116 idênticos) e gerar BICUBIC4× com verificador.
- [x] Reescrever a loja sobre os frames originais; avatares nativos por padrão.
- [x] Suíte `test_shop_original` e seis suítes da loja adaptadas; 20 dirigidas 0 falhas.
- [x] GPU 1920×1080, 120 quadros60Hz, sala/batalha e comparação com `gb-avatar.png`.
- [x] Harness completo (ver HANDOFF).
- [ ] Aceite visual/mouse do usuário; reexportar app quando solicitado.

## Partículas decorativas Mage — ADR-129

- [x] REA emissão/coarse/refino, fábricas, densidade passiva, clock e renderer.
- [x] CrashTexture original65536pixels, UV/quadfloat32 e blendADD nativos.
- [x] Registros determinísticos/copied20Hz; RNGvisual só no apresentador.
- [x] TDD63+206Godot/2Python; FPS10/30/40/60, born1/last15/delete16.
- [x] Revisão independente; corrigir segunda rolagem comum quandoForce0.
- [x] GPU360quadrosFullHD/12casos,pausa30; arena real/retomada/menuclear.
- [x] Harness98suítes/parse/exit0,27046Godot+60Python+29partidas/0,
  hashes estáveis, evidênciaGPU e limitações registradas.
- [ ] Aceite visual humano e execução dinâmica do clienteWindows separados.

## Climas secundários Mage — ADR-128

- [x] REA calendário/vento/stage, Moon/Eclipse e anexos elétrico/Thor.
- [x] Fixtures independentes, estado copiável e mesmo passo real/previsão.
- [x] Substituir bridges no modoMage e conservar outras duplas.
- [x] Extrair três texturasXTF e portar quads/UV/blend/clock das colunas.
- [x] Revisão independente; corrigir confusão17e4 percentual ×15c0 Force.
- [x] GPU1920×1080/540quadros, seis casos, pausa30 idêntica por caso.
- [x] Harness95suítes/parse/exit0,26775Godot+58Python+29partidas/0;
  UI final49/0 e consolidação26777; hashes/evidências/limites registrados.
- [ ] Aceite visual humano, escuta e mouse; execução Windows não realizada.

## Lightning: revisão de batalha pelo cliente — ADR-127

- [x] Fixar PE/XFS/DAT e realizar11consultasGhidra12.2/JDK26, extratos/ASM/strings.
- [x] Especificação/plano antes do código, matriz e limites emLIGHTNING_CLIENT_REVIEW.
- [x] T1stride3/T2stride8, sóterreno; primeira superfícievertical/duasdiagonais.
- [x] SSraio120estrito/strikeT1, choque76/76/46, chain20 e ordem letal.
- [x] Dano/Defense/caixas/crateras; Force+3/+8/+8 e tornado24.8 compartilhados comCPU.
- [x] 524quadros/EPAs/PCM auditados; raioXTF/UV/alpha nativos;SSglowADD.
- [x] Dead oculta avatar/efeitos; montagem/HD em vida e originais preservados.
- [x] GPU300T1/T2/SS+300vento/tornado+150poses, dois sentidos e pausas30idênticas;
  sala/Miramo reais, HUD, retomada e limpeza de dados/RIDs ao sair.
- [x] Harness final25416Godot+55Python+29partidas/0,90suítes/parse/exit0;
  revisão independente semP1/P2; docs/hash/limites registrados.
- [ ] Aceite visual/escuta/input do usuário e execução dinâmicaWindows separados.

Semapp/export/PCK/ZIP/versão/commit/push. Bridges restantes de clima/itens,
origem/apoio e scheduler explícitos; trabalhoMage simultâneo preservado.

## Mage: assets, força e Tempo — ADR-126

- [x] REA do MainAction, laser, T1/T2/SS, atributos, dano/contato e EMP.
- [x] Dados nativos e divisão1/2/1, dano linear/scanlines/terreno1px.
- [x] EMP esgota escudo antes do blast; raio estrito150 no hotspotY−10.
- [x] Tornado preserva velocidade/vento; borda do T2 usa ponto da hélice.
- [x] Revisão independente corrigiu umP2 de borda; revisão final semP1/P2.
- [x]4054checks Mage,567fixtures independentes de distância e489quadros/PCM.
- [x] GPU480quadrosFullHD/dois sentidos, ambos cenários/pausa30; sala e
  arena Miramo/HUD/T1/T2/SS com pausa/retomada; vídeo emdocs/mage-review.
- [x] Consolidar20598checksGodot+48Python+29partidas/87suítes aprovadas;
  referência de botões reanexada/repetida e limite do exit1 parcial registrado.
- [ ] Aceite visual do usuário, escuta e execução dinâmica do cliente original.

Ver `MAGE_CLIENT_REVIEW.md`: demais climas/calendário, itens, muzzle/apoio e
limite12s continuam bridges identificadas. Semapp novo, versão, commit/push.

## Aduka: dano/colisão/clima e T2 com3 criaturas — ADR-125

- [x] REA dos consumidores nativos de dano, escudo/XP, caixa e contato.
- [x] Portar queda linear/passes inteiros e cratera, sem inversa de distância C#.
- [x] Máscara1px original, stride8/refino1, raioThor2 e snapshot profundo.
- [x] T2 com3emissões explícitas e alpha do asset original legível no mapaHD.
- [x] REA/porte do tornado: velocidade conservada, duas inversões, saída3 e vento.
- [x] Force separado;616fixtures de dano e2000ticks de tornado independentes.
- [x] Revisão independente: corrigir assimetriaLUT/Y0 e preservar efeitoBunge.
- [x] GPU Miramo: três criaturas visíveis, feixe, HUD/saída;300quadros de
  T1/T2/SS e300de vento/tornado, dois sentidos e pausa30 idêntica.
- [x] Harness final16544checksGodot+44Python+29partidas/0,84suítes/parse/exit0;
  registro e limites atualizados, semapp/export/commit/push.
- [ ] Aceite visual/escuta do usuário e execução dinâmica do cliente original.

Limites globais de clima, itens, muzzle/apoio e coordenadas continuam
identificados no registro; sem publicar/reexportar aplicativo.

## Auditoria da família Aduka — ADR-124

- [x] Fixar PE/XFS; pesquisar MainAction, vtables, impacto/Thor e renderer.
- [x] Matriz e plano antes do código: `ADUKA_AUDIT.md`.
- [x] Reproduzir divergências e corrigir assets/camadas/Thor/sons.
- [x] 495quadros/PCM/ASM auditados; harness13241Godot+42Python+29partidas/0.
- [x] Corrigir dois P2 de HUD/limpeza; revisão final aprovada e quick13253/0.
- [x] GPU300quadros/dois sentidos/pausa30; T2 na arena real, HUD/saída por pixels.
- [x] Registro e limites em `ADUKA_AUDIT.md`; sem app/versão/commit/push.
- [ ] Aceite visual e escuta do usuário; dano/colisão comuns ainda adaptados.

## Centralização do piloto Aduka — ADR-123

- [x] Orientação aprovada; delimitar só compensação horizontal constante.
- [x] Conferir XFS/tank16 e pontos/poses; plano em `ADUKA_CENTER.md`.
- [x] Aplicar(+8,0) ao encaixe no catálogo/consumidor, sem modificar fontes.
- [x] GPU sala A/B antes/depois, padrão/HD, seis poses/dois sentidos;
  150quadros, pausa30 idêntica e retomada. `docs/aduka-center`.
- [x] 1018checks/0 em 11suítes; registrar resultados/limites no HANDOFF.
- [ ] Aceite visual do encaixe; orientação anterior aprovada.

## Orientação do Aduka na sala — ADR-122

- [x] Corrigir contrato pela imagem: personagem à direita, mira traseira à esquerda no A.
- [x] Restaurar RiderPivot original e converter apenas orientação da prévia.
- [x] GPU da sala real A/B, padrão/GreatDevil; galeria seis poses/dois sentidos,
  padrão/HD, 150quadros/pausa30 idêntica; `docs/aduka-orientation`.
- [x] 982checks/0 em dez suítes; resultados e limites no HANDOFF.
- [x] Orientação aprovada pelo usuário; centralização posterior pela ADR-123.

## Encaixe do piloto no Aduka — ADR-121

Histórico rejeitado pelo usuário; substituído pela ADR-122.

- [x] Delimitar com o usuário: mover o piloto para a direita, sem virá-lo.
- [x] Inverter somente X do RiderPivot do Aduka no consumidor; fontes intactas.
- [x] 694 checks/0 em oito suítes; GPU150 quadros, seis poses, dois sentidos,
  padrão/HD, pausa30 idêntica e retomada; `docs/aduka-mount`.
- [x] Registrar evidência e limites; sem app novo, versão, commit ou publicação.
- [ ] Aceite visual do usuário.

## Bigfoot com acabamento4× — 25/10/2026, ADR-115

- [x] Plano SDD e ADR antes do código; escopo nas nove folhas originais.
- [x] Gerar BICUBIC4× por quadro com o helper da skill, catálogo e relatórios.
- [x] Integrar densidade só nos recortes de origem, opt-in e fallback por folha.
- [x] test_bigfoot_smooth70/0, regressões1196/0+1772/0, GPU galeria/sala/arena e PCK30/0.
- [ ] Aceite visual do usuário; app novo somente em entrega solicitada.
- [ ] Avaliar o mesmo acabamento para piloto padrão, aura, Mage e demais mobiles se pedido.

## Aceite e versionamento dos ajustes da sala — 25/10/2026

- [x] Aceite visual final do usuário e autorização de commit local.
- [x] Reunir ADR-107 a114: código, assets, fonte original, testes e evidências.
- [x] Verificação atual:1350checksGodot/0,21Python/0,24hashes e diff limpo.
- [x] Manter versão/aplicativo atuais; publicação não solicitada.

## Alinhamento de SETTINGS — ADR-114

- [x] Abaixar os dois T em1px, preservando demais letras/fonte/acabamento.
- [x] Dois checks de topo visível reproduzem o erro;988checksGodot/0 finais.
- [x] GPU4estados/fallback/clique;START inteiro e transparência idênticos.
- [x] Revisão confirma delta exclusivo dos T e1436facesRGBA preservadas.
- [x] Aceite visual do usuário. Sem app novo; ver `SETTINGS_BASELINE.md`.

## Acabamento de SETTINGS — ADR-113

- [x] Preservar fonte nativa e transparência aprovada daADR112.
- [x] Compor contorno único/alpha suave e espaçamento2px sem emendas.
- [x]1436facesRGBA exatas;986checksGodot/0 eGPU4estados/fallback/clique.
- [x] START inteiroRGBA idêntico; quatro bordas transparentes nos dois atlas.
- [x] Revisão final aprovada;PCK96/0/exit0, semoverride local.
- [ ] Aceite visual do usuário. Semapp novo; verSETTINGS_WORD_FINISH.md.

## Alpha e composição da sala — ADR-112

- [x] Remover cenário opaco dos cantos nas texturas reais de START/SETTINGS.
- [x] Isolar glifos nativos, T de START, I limpo, espaçamento e topo comuns.
- [x]1436pixels de faceRGBA originais;1344checksGodot/0 em8suítes.
- [x] GPU confirma fundo nos cantos, lettering START idêntico e clique/modal.
- [x] Revisão final aprovada ePCK isolado96/0/exit0, semoverride local.
- [ ] Aceite visual do usuário. Semapp novo; verROOM_BUTTON_ALPHA.md.

## SETTINGS com fonte completa — ADR-111

- [x] Descartar reconstrução de preenchimento/contorno do catálogo ativo.
- [x] CopiarRGBA nativo completo, lapidando só fundo/junções e alinhamento.
- [x]629núcleos/3156contornos exatos;969checks/0,GPU4estados,PCK79/0.
- [x] Revisão aprovada; margem completa do push e4364pixels no canvas.
- [x] START aprovadoRGBA idêntico; modal e cliques preservados.
- [ ] Aceite visual do usuário. Semapp novo; verSETTINGS_ORIGINAL_LETTERS.md.

## Acabamento de SETTINGS — ADR-110

- [x] Remover mattes/contornos quebrados dos recortes; manter formas nativas.
- [x] Palavra única transparente, quatro estados, baseline/espaço/contorno comuns.
- [x]965checksGodot/0,GPUFullHD e revisão independente com atlas reproduzidos.
- [x] START aprovadoRGBA idêntico; fonte/modal/regras e cliques preservados.
- [ ] Aceite visual do usuário. Semnovoapp; verSETTINGS_LETTERING_FIX.md.

## SETTINGS, modal e fonte original — ADR-109

- [x] START semseta; SETTINGS substituiCHANGE esetacircular.
- [x] Lettering raster dos botões originais, semfonteTTF substituta.
- [x] Janela azul clássica, rádios eOK/Cancel nativos;95glifosASCII dofont.fnt.
- [x] Preservar rascunho/aceite/cancelamento; ESC funciona com foco de texto.
- [x]1317checksGodot/0,21Python/0,GPUFullHD,PCK70/0 e revisão aprovada.
- [ ] Aceite visual do usuário. Semnovoapp; verROOM_SETTINGS_CLASSIC.md.

## Dificuldade, contadores e START — ADR-108

- [x] Dificuldade confirmada ao lado deCPU, fora do painel central.
- [x] Números brancos transparentes sobre base laranja restaurada.
- [x] STARTGAME azul original107×45/quatro estados, alinhado ao rodapé.
- [x] Fonte/HD,catálogo43,extração e42registros/222PNGs prévios preservados.
- [x]1286checksGodot/0,752/0 finais,21Python/0,GPUFullHD,PCK55/0 e revisão aprovada.
- [ ] Aceite visual do usuário; semapp novo. Evidência:ROOM_FINAL_POLISH.md.

## Cards, Ready e placas da sala — ADR-107

- [x] Encaixar mobile na faixa em155 com posições105/563 derivadas do cliente.
- [x] Retirar nome do mobile dos dois cards, incluindoRandom; preservaridle/avatar.
- [x] Ready/chave e placas nativas, refletindo regras offline existentes.
- [x]7PNGs/25janelas4×conservador/fallback,64checks dearte e456assets intactos.
- [x]1093checksGodot/0,21Python/0,GPU17escolhas/24quadros,PCK40/0.
- [x]P2deinput corrigido, cliques automatizados e revisão final aprovada.
- [ ] Aceite visual do usuário; mouse físico/escuta separados. Semapp novo.

Evidência/limites:ROOM_CARD_FIDELITY.md e docs/room-card-fidelity.

## Sala: itens, apoio, mapa e Random — ADR-106

- [x] Catálogo nativo uniforme64×43 com indicação1/2slots e custo.
- [x] Equipamento35/71×31 sobre seis posições; setas encaixadas/rolagem.
- [x] Mobile sobre faixaA/B no chão144 e abaixo do nome, sem seno adicional.
- [x] Idle e avatar animados por elapsed; posição não congelada nem oscilante.
- [x] Random original com avatar real,12quadros4×/fallback e sorteio só noStart.
- [x] Somente título/setas laterais da prévia; um único mapa disponível.
- [x] Regressão1720/0 + rodada final1027/0,21Python, GPU24quadros ePCK109/0.
- [ ] Aceite visual do usuário; escuta/mouse físico separados. Semapp novo.

Evidência e limites: ROOM_POLISH.md e docs/room-polish/render.json.


## Sala conforme foto — 25/10/2026

- [x] Grade5×3 com14comuns+Random; esconder escolhas diretas14/15.
- [x] Random independente para piloto/CPU, sorteado noStart apenas14/15.
- [x] Catálogo único11itens,rolagem/setas,semabas e6slots preservados.
- [x] FaixasA/B nativas nos8lugares,nomes na base e mobiles acima.
- [x] Extrair11PNGs/15janelas conservadoras4×,sem sobrescrever fontes/HD.
- [x] Validar1669checks Godot,21Python,revisão455+7+81,GPU ePCK53/0.
- [x] AtualizarSDD/metadata, sem novoapp/versão/commit/publicação solicitados.
- [ ] Aceite visual do usuário.


## Sala clássica e acabamento4× — 25/10/2026

- [x] Confirmar base anterior versionadad8b50c7 e árvorelimpa.
- [x] Conferir recursos/posições viaGhidra/ASM e extrair39quadros nativos.
- [x] Gerar14PNGs/84células conservadores, catálogo/fallback e fonte preservada.
- [x] Completar mapa/retratos, cabeçalhoGM, clima, avisos e textos/tooltip.
- [x] Preservar grade8×2/16mobiles,estados,6slots,hitboxes e arte de batalha.
- [x] Validar1256checks Godot,21Python, revisão172/0+auditoria95/0,
  GPU1920×1080 ePCK183/0/exit0; documentar/versionar localmente.
- [ ] Aceite visual do usuário; appnovo somente quando solicitado.


## Lobby com acabamento4× — 25/10/2026

- [x] Versionar correção chat/GM:5732568,735checks/0 repetidos antes do commit.
- [x] Ampliar/integrar seis imagens restantes,54células, fallback e geometria.
- [x] Conferir1045checks Godot,21Python, revisão776/0 eGPU1920×1080.
- [x] Conferir PCKisolado223/0/exit0, semoverride/TLSlocal; originais intactos.
- [x] Documentar e versionar localmente o acabamento (ADR-103).
- [ ] Aceite visual do usuário; app novo somente em entrega solicitada.


## Lobby/chat e patente GM — REQ-02/10/12/19, ADR-102

- [x] REA no cliente original: convençãoThorWORD+4, GM20/quadros24.
- [x] Extrair50quadros de insígnias; catálogo/extrator reproduzível.
- [x] Patente separada deXP/level, defaultGM, migração e persistênciav4.
- [x] Corrigir cartão/carteiras, chat/rolagem/entrada e alinhamento dos filtros.
- [x] 1086checks/0; teste novo96/0 e comparaçãoXFS repetidos pelo revisor.
- [x] GPU1920×1080 normal/stress e PCK isolado109/0, semoverride/TLSlocal.
- [x] Revisão independente, parse/Python/whitespace e registros finais.
- [ ] Aceite visual pelo usuário; app exportado permanece anterior.

## Versionamento local autorizado — 25/10/2026

- [x] Revisar alterações da sessão anterior para commit local, sem envio ao remoto.
- [x] Reexecutar regressões dirigidas: 778 checks Godot/0 falhas e 21 testes Python aprovados.
- [x] Conferir whitespace e cópia Codex da skill client-port (9 arquivos idênticos).

## Aplicação bicúbica e skill — REQ-02/12/19/20, ADR-101

- [x] Registrar aprovação do EXIT e autorização para aplicar ao lote.
- [x] Helper BICUBIC por quadro, alpha preservado, grade/saída validados.
- [x] Gerar42atlas/197estados em `buttons_smooth_4x`; EXIT coincide com a prévia.
- [x] Manter180arquivos de fontes/exatos intactos e atualizar consumidor/preset.
- [x] Preservar layout/hitboxes/estados;778checks Godot e21testes Python aprovados.
- [x] GPU1920×1080: alterações só nos botões; PCK isolado92/0/exit0.
- [x] Skill com receita conservadora, modo exato e checker seguro; instalação sincronizada.
- [x] Revisão independente aprovada; estrutura/links/14arquivos/21testes da instalação conferidos.
- [ ] Inspeção visual integral pelo usuário e eventual reexportação do aplicativo.

Registro: `CLASSIC_BUTTONS_SMOOTHING.md`; capturas/ZIP em `docs/classic-buttons-smoothing`.

## EXIT — validar suavização antes de lote

- [x] Testar duas prévias IA; registrar desvios e rejeitá-las para produção.
- [x] Registrar escolha do usuário por suavização algorítmica conservadora.
- [x] Produzir EXIT BICUBIC1712×180, quatro estados alinhados, alpha preservado e zero padding.
- [x] Comparação antes/depois com quatro estados e slider conferidos; fontes/atlas ativo intactos.
- [ ] Aceite visual do usuário antes de qualquer integração ou lote.

Prévia: `docs/exit-restoration-preview/exit-4x-bicubic.png`. Registro:
`CLASSIC_HD_RESTORATION_SKILL.md`. Pixels/tons interpolados, sem alegar cópia exata.

## Botões4× integrados — REQ-02/12/19/20, ADR-100

- [x] Usar atlas4× em `ClassicChrome`, com validação e fallback nativo.
- [x] Manter tamanho lógico, layout, estados e hitboxes; recortes de textura×4.
- [x] Importar42PNGs; incluir JSON nativo eHD no preset de exportação.
- [x] Teste dirigido antes/depois; suíte nova544/0 e regressões, total735/0.
- [x] GPU1920×1080: lobby/sala idênticos em todos os bytesRGBA na troca de atlas.
- [x] PCK isolado91/0/exit0;42atlas/catálogos presentes, override/TLS local ausentes.
- [x] Revisão independente aprovada e hashes das fontes/PNGsHD preservados.
- [ ] Aceite visual do usuário, escuta/mouse manual; aplicativo não reexportado.

Registro: `CLASSIC_BUTTONS_HD_INTEGRATION.md`. Capturas em `docs/classic-buttons-integration`.

## Demais botões clássicos4× — REQ-12/19/20, ADR-099

- [x] Inventariar42atlas e conferir contra todos os PNGs de botão `b_*`.
- [x] Ampliar41atlas restantes e reunir o CREATE já validado em `assets/hd/classic/buttons_4x`.
- [x] Preservar197estados/ordem/células, cores, alpha e alinhamento, sem margens novas.
- [x] Checker42/42 e enumeração independente de8087792pixels, zero divergências.
- [x] Conferir95arquivos de origem por hash antes/depois, todos intactos.
- [x] Catálogo e relatórios por atlas; ZIP com42PNGs+catálogo, CRC/hashes válidos.

Registro: `CLASSIC_HD_RESTORATION_SKILL.md`. Sem integração ao runtime ou build.

## CREATE4× exato na skill HD — REQ-12/19/20, ADR-099

- [x] Repetir tentativa IA com contrato explícito; rejeitar2164×726 por aspecto/margens/cores.
- [x] Registrar escolha do usuário por ampliação determinística com pixels exatos.
- [x] Entregar PNG1712×180, quatro estados, sem margens acrescentadas.
- [x] Conferir308160pixels e648cores por enumeração independente, zero divergências.
- [x] Helper e checker `--exact-pixels`, com15testes aprovados.
- [x] Revisão independente aprovada; cópia instalada sincronizada e15testes aprovados também nela.

Arquivo: `docs/classic-hd-restoration/output/create-4x.png`. Registro em
`CLASSIC_HD_RESTORATION_SKILL.md`. Aceite visual/integração não presumidos.

## Skill HD: restauração fiel — REQ-12/19/20, ADR-099

- [x] Reproduzir reconstrução/volumes suaves na skill antiga em contexto independente.
- [x] Adotar prompt integral do usuário, fonte visual única e contrato4×/alpha/estados.
- [x] Separar restauração de adaptação/rig/efeitos aprovados.
- [x] Validar três PNGs de `assets/classic`: todos rejeitados; brutos/prompts/hashes preservados.
- [x] Avaliação comportamental posterior em cinco cenários; checker com9testes aprovados.
- [x] Sincronizar a skill instalada com backup e conferir9testes/estrutura/links/hashes.
- [ ] Aceite visual de arte futura e integração: nenhum candidato atual é conforme.

Registro: `CLASSIC_HD_RESTORATION_SKILL.md`. Runtime/build/versão preservados.

## Lobby clássico e sala — REQ-02, ADR-096

- [x] Extrair `gamelist_back`/`ready_back` e os botões EPA para `assets/classic`.
- [x] Abrir o lobby na entrada; Create chega à sala 1×1 já existente.
- [x] Deixar Buddy de fora; Ranking e Join desabilitados; sem rede.
- [x] Conservar mobile, CPU, itens, apelido, dificuldade, clima e Iniciar.
- [x] Loja volta à tela que a abriu. EXIT do lobby encerra; EXIT da sala volta ao lobby.
- [x] Suítes de cena: 336 checks, 0 falhas (`test_scene`, `test_items_scene`, `test_roster`, `test_bigfoot`, `test_classic_mobiles`, `test_shop_wide`).
- [x] A grade é a única escolha de mobile; lugares A/B mostram avatar do perfil e mobile. Sem modal de mobile.
- [x] Ícone de Knight e Aduka sem o Armor por baixo; item de 2 slots é uma peça só nos dois lugares.
- [ ] Aceite visual do lobby e da sala, e escuta. App não reexportado. Cliente original não executado.

## Rastro só no T1 do Raon — ADR-120

- [x] Usuário recusou o rastro nos outros tiros; `has_trail` limita ao T1 do Raon.
- [x] Revertidos Nak, espelho Facing e T2/SS do Raon; `test_raon_trail` 93/0; harness rápido 13202/0.
- [ ] Aceite visual do T1 no jogo.

## Rastro em todas as balas comuns — ADR-119 (substituída pela ADR-120)

- [x] Censo do slot3 de todas as classes: rastro, rastro+espelho (`0x488880`) ou desenho próprio.
- [x] `ClassicSprite.trail_style/facing_flip/_draw_bullet`, cauda após impacto para qualquer mobile com rastro; Nak com cópias na orientação aprovada.
- [x] `test_raon_trail` 95/0; Python 13/13; `check.sh --quick` 13204/0.
- [x] Substituída pela ADR-120 a pedido do usuário.

## Rastro das balas Raon — ADR-118

- [x] Vídeo de referência (YouTube fd9VsdZQbsI, 1:15–1:20): T1 com cauda de cópias translúcidas.
- [x] Binário: publicação 0x458690, render 7..0 com alfa 255−32k, deslocamento por quadro, 1 quadro/tick.
- [x] `trail_levels`/`lingering_levels` (cauda escoa após o impacto) para o Raon; `test_raon_trail` 45/0; Python 12/12; harness rápido 13154/0.
- [x] Usuário pediu “Adicione rastro”: estendido a todas as balas comuns (ADR-119).
- [ ] Aceite visual do usuário.

## Minas Raon no terreno — ADR-117

- [x] Relato do usuário: robôs do T2 virados, mina deve estourar ao encostar, falhas ligadas ao terreno.
- [x] Ghidra (r1..r5): AnimateMine/SuperMine, inclinação 0x4986a0, desenho 0x499d50/RayonTexture, raio 8 do bloco S2/SS.
- [x] Mina no pixel do chão, inclinação nativa, queda/quique, remoção fora do mundo, gatilho 8 px pelos pés, explosão y−10.
- [x] Desenho girado pela inclinação e espelho correto; supermina detona junto de outra mina.
- [x] `test_raon_mines` RED→33/0; Python 11/11; harness 13102 Godot/80 suítes/partidas, exit0.
- [x] GPU em relevo inclinado `tests/capture_raon_mines.gd`: 330 quadros, pausa30 idêntica, duas detonações.
- [x] T1 "maior/mais extenso": rastro nativo de 8 níveis (ADR-118) a partir do vídeo de referência.
- [ ] Aceite visual, escuta/mouse; app não reexportado; busca nativa de 30 px da mina enterrada e brilho por cima pendentes.

## Tiros Raon T1/T2/SS — ADR-116

- [x] Reproduzir com GPU real e testes RED (39 falhas em `test_raon_shots`).
- [x] Fixar ASM/dados: idx0/2/3, força ±15 (0x794bf0), SS +15, Simulate sem HitTestMobilesAndJewels, direção vx>0.
- [x] T1 fases comum/0/180; T2 P+15/P−15 sem leque; SS P+15; balas de mina atravessam mobiles.
- [x] Prova Python do PE 9/9; `test_raon_shots`, `test_raon_effect`, integração especial.
- [x] Captura GPU temporal 3 tiros × 2 sentidos, pausa30 idêntica e retomada.
- [x] Harness completo: 13062 checks Godot, 33 Python, 29 partidas, parse e exit0.
- [ ] Aceite visual do usuário, escuta/mouse; app não reexportado; cliente original não executado.
- [ ] Pendentes: ponto exato do plantio, rotação do sprite pelo heading, contato/encosta das minas.

## ASate/JD/Aduka/Raon 0.20.5 — ADR-094

- [x] Investigar os quatro mobiles com Ghidra/ASM/dados e fixtures independentes.
- [x] Corrigir Ion/filhos, cristais JD, Thor Aduka e tiros/minas Raon.
- [x] Integrar autoria, cópia profunda, fim de efeito/turno e candidatos da CPU.
- [x] Preservar Thunder/Thor anexos e impedir multiplicação por filhos.
- [x] Resolver minas S2 antes do input; SS mantém o turno até detonar.
- [x] EPA, recursos originais e laser Thor aditivo; PCM Ion T1/T2 separado.
- [x] Harness completo11493 checks Godot/29 Python/29 partidas e parse sem falhas.
- [x] App/ZIP0.20.5 assinados, versão/CRC e PCK isolado68/0 conferidos.
- [ ] Executar captura GPU: script pronto, bloqueio FontRegistry/LaunchServices antes do primeiro quadro.
- [ ] Aceite visual do usuário e escuta manual; cliente original não executado.

Plano e limites: SPECIAL_MOBILES_CLASSIC_FIX.md e quatro registros por família.

## Sala inicial 1×1 — REQ-02/09/36, ADR-092

- [x] Trocar o cartão “Preparar treino” pela sala com piloto, máquina e Miramo.
- [x] Menu da partida com apelido, dificuldade e clima; Aceitar grava, Cancelar restaura.
- [x] Mobile em popup próprio; itens no PopupSelectItem; Iniciar num clique.
- [ ] Aceite visual do usuário na sala, no menu da partida e no popup de mobile.
- [x] Botão CPU escolhe o mobile da máquina; o pareamento antigo segue como padrão (ADR-093).
- [ ] Aceite visual da escolha do mobile da CPU.
- [x] Sala desenha o mobile no casco nativo de 60 px (ADR-095).
- [ ] Aceite visual do tamanho do mobile na sala.

## Ghidra na skill de porte — REQ-12/19/44/45, ADR-091

- [x] Adotar Ghidra headless direto e incluir runner/exportador reproduzíveis.
- [x] Validar importação nova, entradas indicadas, dados/vtable e22extratos
      idênticos na reabertura; ausência de função retorna falha explícita.
- [x] Validar5testes do runner e8checks independentes de LUT/seção no Godot;
      suites dirigidas1368/0. Estrutura/links/UI/alias conferidos.
- [x] Aplicar a skill em contexto independente antes e depois da atualização;
      reproduzir/corrigir cleanup de descendentes resistentes ao timeout.
- [x] Revisão para commit local autorizada após pull/merge: cinco testes do
      runner aprovados; override local excluído do versionamento.

Registro: GHIDRA_SKILL_VALIDATION.md. Sem port/runtime/build novo nesta tarefa.

## Avaliação Ghidra — REQ-12/19/44/45

- [x] Testar instalação12.2/Java25 no PE local, com hash preservado.
- [x] Exportar8rotinas de tiros/render Mage após indicar4entradas conhecidas;
      reabrir projeto e conferir24extratos idênticos.
- [x] Comparar cobertura ASM com extratos Hopper e verificar política do REA:
      6.7.0 aceita12.1.x, rejeita12.2; CLI direta funciona.
- [x] Registrar comandos, ajustes de cache/projeto e limites em GHIDRA_EVALUATION.md.
- [ ] Integração MCP com12.2 depende de conector compatível; configuração global preservada.

## Bigfoot/Mage originais 0.20.3 — REQ-12/19/20/45

- [x] Extrair tank2/tank5, EPA, RiderPivot, tiros/luzes/impactos em original/.
- [x] Ativar ClassicSprite e composição Mage original, escala nativa, miras/auras originais.
- [x] Preservar HD anterior, avatares/equipamentos, regras, IDs e perfil.
- [x] Oráculo de pixels/hotspots; regressão ativa 39/0; harness 8059 checks,
      17 testes Python, 29 partidas e parse aprovados.
- [x] Galeria GPU 1920×1080/210 quadros/60 Hz; pausa 30 quadros idênticos.
- [x] App/ZIP 0.20.3, assinatura/CRC/versão e PCK isolado 44/0/exit0.
- [ ] Captura específica menu/loja/arena (UI timeout); galeria e suites concluídas.
- [ ] Aceite visual do usuário; escuta e mouse manual.

Ver ORIGINAL_MAGE_BIGFOOT.md e ADR-089; composição dos lasers Mage permanece adaptação.

## Catálogo clássico de avatares (REQ-46, ADR-089)

- [x] Conferir `avatar.xfs` com o TestClient do gunbound-launcher (mesmo SHA-256, versão 280, 562 registros).
- [x] Índice `classic.json` com slot, preços, status e texto CP949; nenhuma peça removida.
- [x] WORD/DWORD do gunbound-server: bit 15 masculino, slot corpo/cabeça/olho/bandeira, conjunto do `amigos` e padrões `/gender`.
- [x] Love Cupid (id 143) e `ff.dat` vazio permanecem fora do catálogo comprável.
- [x] Chaves e categoria da loja preservadas para equipamento já salvo.
- [x] `test_xfs_import.py` (12) e `test_xfs_catalog.gd` (3816 checks, zero falhas).
- [x] Regressão de loja/perfil/atributos/HD: 2178 checks, zero falhas.
- [x] No merge com a `main`, REQ-45/ADR-082 permanecem do roster e do chifre; este catálogo usa REQ-46/ADR-089.
- [ ] Usuário validar na loja as descrições com reticência e o nome coreano do concurso.
- [ ] App não reexportado nesta entrega.

## Primeiro segmento do T2 do Turtle (20/11/2026)

- [x] Corrigir a borda traseira do primeiro segmento do T2 segundo a ADR-087.
- [x] Comparar vértices nos dois sentidos e na força mínima. Oito falhas
  reproduzidas antes da correção, 914 verificações aprovadas depois e
  48 casos da sondagem coincidentes com o PE.
- [x] Validar o desenho na GPU e registrar os limites em
  [TURTLE_T2_FIDELITY.md](TURTLE_T2_FIDELITY.md).

## CPU anda e usa itens (REQ-08, ADR-168, 20/12/2026)

- [x] Cura (Energy Up) no início do turno da CPU, por TurnActions.
- [x] Busca de movimento em cópias no worker e caminhada pelo orçamento comum.
- [x] Item de tiro (Dual/Dual+/Power Up/Thunder/Blood) só com acerto previsto e sem SS.
- [x] CPU com o loadout padrão da sala; sem sorteios novos; regressão intacta.
- [x] Suíte test_cpu_tactics (41 checks) e suítes vizinhas locais.
- [ ] Bateria completa e partidas no CI.
- [ ] Aceite do usuário: suposições S1–S5 de CPU_TACTICS.md e visual em jogo.
- [ ] Teleport/Change Wind pela CPU (fora deste corte).

## Novos gráficos em beta — REQ-HD-BETA (22/12/2026)

- [x] Gerar as peças de Dragon e Bigfoot e encaixar nos quadros nativos.
- [x] Corrigir o olho do Bigfoot apontado pelo usuário.
- [x] Ligar a opção em Configurações, com retorno ao original.
- [x] Teste dedicado, suítes vizinhas e captura da sala e da batalha.
- [x] Aprovação do visual pelo usuário (22/12/2026).
- [x] Opção renomeada para “New Graphics (beta)”, chave única dos novos gráficos.
- [ ] Validação do usuário na branch `claude/mobiles-hd-beta`.
- [x] Tiros e explosões do Bigfoot (lote 1), ligados só durante a partida.
- [x] Tiros, faíscas, filhotes e explosões do Dragon (lote 1).
- [x] Bombas e explosões do Bigfoot refeitas com fases em alta resolução.
- [x] Aprovação do lote 1 pelo usuário.
- [x] Tiros e explosões de Armor, Trico, Boomer e Nak (lote 2).
- [x] Aprovação do lote 2 pelo usuário.
- [x] Tiros e explosões de Mage, ASate, Lightning, JD, Aduka e Knight (lote 3).
- [x] Aprovação do lote 3 pelo usuário.
- [x] Tiros e explosões de Ice, Turtle, Raon e Grub e o cristal do JD (lote 4, último).
- [x] Aprovação do lote 4 pelo usuário (23/12/2026).
- [x] Decidir sobre o corpo dos outros 14 mobiles: em lotes pequenos (23/12/2026).
- [x] Corpo de Armor, Trico e Ice (corpos, lote 1), carregado só para os mobiles em tela.
- [x] Aprovação do lote 1 dos corpos pelo usuário (23/12/2026).
- [x] Corpo de Boomer, ASate, Turtle e Knight (corpos, lote 2).
- [x] Aprovação do lote 2 dos corpos pelo usuário (23/12/2026).
- [x] Corpo de Raon, Lightning, JD e Aduka (corpos, lote 3).
- [x] Aprovação do lote 3 dos corpos pelo usuário (24/12/2026).
- [x] Corpo de Mage, Nak e Grub e luz do casco dos dois últimos (corpos, lote 4, último).
- [x] Aprovação do lote 4 dos corpos pelo usuário (24/12/2026).
- [ ] Decidir sobre o piloto.
- [x] Bateria completa e partidas no CI (PR 89, `a2c38dcc`, opção desligada nas partidas).
- [ ] Android com a opção ligada.

## Tela preta ao voltar rápido no Android (REQ-ANDROID-V1, ADR-169, 24/12/2026)

- [x] Reproduzir com Home e retorno reais em emulador API 36.
- [x] Confirmar a causa no motor e recuperar a superfície no jogo.
- [x] Suíte test_android_surface_guard, com falha antes da correção.
- [x] Comparar com e sem o vigia no projeto mínimo e no jogo.
- [ ] Smoke Android (API 24 e 36) e bateria completa no CI.
- [ ] Aparelho físico.
