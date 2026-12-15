# Recuperação do PR57 e desempenho Android — 16/11/2026

REQ-ANDROID-V1/A1–A8. Pedido atual autoriza corrigir, otimizar, enviar e fazer
merge do PR57 após todos os gates. Substitui a reserva anterior de merge pelo
usuário. Play Store, credenciais persistentes e redesenho continuam fora.

## Instalação do APK na API 24

O [run da main](https://github.com/guichafy/gunbound-recomp/actions/runs/44475488246)
falhou em duas tentativas em `adb install -r`, com timeout de 120 s antes
do primeiro lançamento. O primeiro artefato registra boot completo na API 24
e o mesmo hash no candidato e no relatório aprovado da API 36. O log de
falha localiza a operação travada. A subetapa interna do instalador ainda
depende de confirmação.

O fluxo da API 24 usa `adb install --no-streaming -r`. O ADB primeiro envia
o APK como arquivo e depois chama o gerenciador de pacotes. A API 36
continua usando a seleção automática do ADB. O smoke registra a rota e
a saída parcial em caso de timeout, sem repetir a instalação. O APK
mantém os bytes, a assinatura e as verificações de UI/persistência.
[Implementação do ADB no AOSP](https://android.googlesource.com/platform/packages/modules/adb/+/refs/heads/main/client/commandline.cpp).

- [x] Cobrir a escolha das duas rotas e o timeout com testes dirigidos.
- [ ] Executar o smoke integral nas APIs 24 e 36 no PR e conferir os hashes.
- [ ] Confirmar o build e o smoke do novo commit na main e a publicação do CI.

## Design e execução

Manter Godot/GL Compatibility e a apresentação aprovada. Medir antes/depois
no mesmo AVD ARM64/API36, resolução e cenários, declarando os limites de
emulação. Otimizar somente custos comprovados de apresentação/recursos;
CPU, física, colisão, roster, mapas e perfil permanecem equivalentes.
Não reduzir gates, omitir suítes ou aumentar timeout para esconder falhas.

- [x] Reproduzir falhas do run43750784089: fixture Android sem diretório em
  checkout limpo; seleção de bash/stub no Windows; registro do emulador no SDK.
  Fixar com regressões e executar testes de automação e cenas afetadas.
- [x] Instrumentar cenário reproduzível e coletar baseline de frame/CPU/memória.
  Identificar custo dominante e corrigir com teste de invariantes; comparar
  imagens, cenário e medidas antes/depois no mesmo ambiente.
- [ ] Executar regressão, exportar/inspecionar APK, executar smoke Android e
  solicitar revisão independente do delta antes de integrar.
- [ ] Atualizar requisitos/decisões/handoff/issues e descrição do PR com provas.
  Enviar branch; acompanhar todos os checks do SHA final sem bypass, fazer
  merge protegido e acompanhar a execução da main.

## Foco de revisão

Checkout vazio versus arquivos locais prévios; Git Bash versus WSL/quoting;
metadata do SDK versus bytes travados; invalidação de cache/recursos; pausa,
retomada, animação e entradas conservando a mesma saída visual e mecânica.

## Evidência inicial

Mac e Windows: layout acessa shop nula após save_profile retornar false;
lifecycle falha após a mesma navegação recusada. Falta .tools/android-v1 no
prepare_test_dirs. Windows: testes invocam bash do PATH e executável stub
POSIX; seleção precisa ser explícita/portável. Android: avdmanager informa
que package emulator não está instalado embora o binário tenha sido extraído.
As causas SDK/Windows serão confirmadas por reprodução específica.

## Decisão de desempenho

Inventário de texturas/AVD: aproximadamente835MB carregados,388texturas no
lobby desktop; o catálogo de16sprites é construído antes de qualquer seleção.
Maior folha ativa Bigfoot4× tem6880×6240 (171,7MB RGBA sem mipmaps).
Preservar essa folha aprovada. Em Android, iniciar catálogo vazio; carregar
somente os IDs apresentados e descartar os outros em transições sala/batalha.
Preparar ambos antes de BattleArt.reset para preservar native_animation/EPA.
Desktop e factory completa usada pelos testes continuam disponíveis.

Regressão: catálogo Android inicial vazio; selecionar os16IDs em sequência,
conservar ambos sprites/poses e manter somente IDs visíveis. InvalidID retorna
null. Comparar APKs e sequência raster idêntica com o mesmo seed/frames.
Diagnóstico mede240frames por cenário (60warmup+180amostras), passo1/60 fixo,
SOLO/rajadaBigfoot/JEWEL emNirvanaA; registra intervalos, CPU, drawcalls e bytes.
Não é o orçamento físico60s; não afirmar aceite físico com esses dados.

## Validação local observada — 17/11/2026

- Automação105 testes/4,789s, sem falhas, Ruff/diffOK.
- Recursos130/0; sete cenas962/0 antes do guard de minas.
- GPU comparação HEAD4be8312e versus implementação:3/0, raster final idêntico
  em SOLO/BigfootT2/JEWEL,1440frames processados no total,1280×800.
- APK diagnóstico1760ff1721d823314764ba8b1c912ac96ad61f1a80d76924a0c7ae4070afc7d4:
  assinatura/alinhamento16k/recursos aprovados; AVD ARM64/API36:48tiros,66mapas,
  22JEWEL eUI3, zero falhas.
- Texturas antes→depois:835863250→517618654 bytes SOLO (−38,1%);
  835203714→516959118 na rajada;835898234→242207890 JEWEL (−71,0%).
  Drawcalls91/92/102 iguais. JSONs em ../android-v1/pr57-recovery/.
- O depois foi medido enquanto o harness concorreu pelaCPU: intervalos de
  frames não são uma comparação justa deFPS. Não afirmar aceleração ou
  orçamento físico aprovado. Benefício comprovado é memória/carregamento.
- Matriz dos16 IDs passa; sprites auxiliares de Raon só carregam quando
  minas/cristais existem. Não iniciar catálogo completo no lobby Android.

Referência de dados modernos: implementação nativa AOSP
[createUserData](https://android.googlesource.com/platform/external/qemu/+/refs/heads/emu-32-release/android-qemu2-glue/main.cpp)
aceita data/empty_data_disk e cria ext4 no boot. A reprodução com CLI19
passou da falha de pacote à falha userdata.img após registrar package.xml,
comprovando as duas incompatibilidades antes de enviar a correção.
Boot completo Linux das duas imagens ainda depende do novo run remoto.

Revisão independente encontrou um P2 adicional: loading ainda desenhava o
modelo da partida anterior sob a sala, alternando carga/liberação da dupla
anterior e da nova a cada quadro. Loading agora usa o caminho frontal.
Regressão por cinco quadros reais: RED132/2, GREEN132/0; verifica
Bigfoot/Mage→Grub/Lightning sem nenhuma recarga dos IDs antigos.

Revisão final independente aprovou o delta sem P1/P2 pendente após esse ajuste.

## Segundo run remoto e legibilidade dos controles

Run44085206451/head0467d9f5: lint e versão PASS; API36 iniciou no Linux com a
definição moderna, mas o diagnóstico recusou erros de link de shader no
SwiftShader GLES legado (GL_MAX_FRAGMENT_UNIFORM_VECTORS261).
Fonte primária: [Godot109550](https://github.com/godotengine/godot/issues/109550),
mesma falha confirmada em4.7.2 com swiftshader_indirect. Usar backend moderno
`swiftshader`, já executado no AVD Mac via ANGLE, mantendo fail-closed nos logs.
Regressão de boot RED→GREEN prende driver e espera Android pronto.
Windows/macOS foram cancelados nesse run e não contam como gates aprovados.

APK candidato local mostrou rótulos cortados a160dpi (CAMERA→CAME,PAUSE→PAU),
mesmo tamanho do alvo48dp. Corrigir escala de fonte por dp e medir largura/altura
para texto completo; câmera ativa em duas linhas. Nenhuma mudança nas áreas de
toque, no mundo ou nas regras. RED332/1→GREEN352/0; faixa final552/0.
A comparação GPU3/0 acima precede somente essa correção intencional dos rótulos.

Regressão completa observada:1200,528s/103partidas/141suítes/92.895checks/
233Python, sem falhas. Inclui132checks de recursos e precede somente fonte
dos rótulos/driver de CI. Relatório durável em ../android-v1/pr57-recovery/.
Não repetir partidas por ajustes de texto ou do driver do emulador; manter
faixa afetada e os gates completos remotos do novo head.

Automação final106/0 em4,960s, Ruff/diffOK; revisão independente do delta
fonte/driver semP1/P2. Smoke local do candidato c75fffc6 foi interrompido
por desconexões transitórias do ADB após relaunch (emulator-5590 desaparece
e retorna); não conta como PASS. Não repetir ações de entrada cegamente.
O smoke completo no AVD limpo da CI continua obrigatório antes do merge.

## Seleção explícita de ANGLE no Linux

Run11744092615983/head7285fc50 manteve o erro261: o próprio log de boot
mostra OpenGL ES3.0 SwiftShader4.0.0.1, apesar do nome swiftshader.
O [código AOSP de seleção](https://android.googlesource.com/platform/external/qemu/+/refs/heads/emu-master-dev/android/android-ui/modules/aemu-gl-init/src/android/opengl/emugl_config.cpp)
explica a diferença: Mac redireciona swiftshader para swangle; Linux conserva
o GLES antigo. Usar `-gpu swangle` explicitamente nas duas APIs Linux.
[Documentação Android](https://developer.android.com/studio/run/emulator-acceleration)
define swangle como SwiftShader via ANGLE. Emulador instalado confirmou o
mesmo em -help-gpu. Regressão prende essa seleção: RED swiftshader≠swangle,
106testes de automação GREEN. Não mudar shader do jogo ou ignorar o erro.

## UI final e aviso do Android — fechamento local

Run11844094721710 com swangle passou o diagnóstico completo Linux/API36.
Candidato falhou no OCR do lobby: screenshot mostra aviso SystemUI, segunda
frase truncada pelo Tesseract. Consultar hierarquia uiautomator do AVD: exigir
package com.android.systemui, título exato, Got it único/habilitado/clicável,
bounds positivos dentro da screenshot. Apagar o XML temporário antes/depois.
Confirmação por ausência do aviso após um toque, sem aceitar diálogos do jogo.
Teste negativo recusa package do app, título ausente, duplicata e bounds inválidos.

Leitor de alvos agora une duas linhas somente com sobreposição horizontal≥70%
e distância≤altura de linha, mantendo fullmatch e rejeição de ambiguidade;
CAMERA/ON deve continuar comprovado. Pan pode ser repetido até3vezes somente
após observar de novo o toggle (turnos o resetam), mantendo ON antes/depois do
gesto final e sem repetir comando após falha de transporte. Não comprova
deslocamento numérico do mundo nem tiro/multitouch/áudio.

Candidato c75fffc646eb9b53061272419029a9eede38e4f1774ed24e2682dceec6b666f1
no AVD ARM64/API36: lobby/loja/SOLO/JEWEL/Back/Home/Retomar/IME/perfil e câmera
ON/OFF passaram. Em JEWEL, pan fez duas tentativas após reset; captura final
confirmou ON e depois OFF. Relatório ../android-v1/pr57-recovery/candidate-ui.json.
Isso sucede as tentativas interrompidas em5590 e a correção dos rótulos.

Consulta SystemUI nova testada separadamente no mesmo AVD: aviso reproduzido
com o estado de confirmação temporariamente limpo e restaurado no final;
alvo Got it observado, fechado e consulta posterior retornou None.
Prova em system-ui-real.txt. O fluxo completo da CI com essa consulta ainda
precisa passar no head novo, incluindo API24.

Automação109/0 em5,150s, Ruff/diffOK e revisão independente semP1/P2.
Novos testes tiveram RED antes das correções (wrap, reset da câmera e XML).

## Reconhecimento dos botões raster do cliente

Run119 removeu o aviso SystemUI corretamente; lobby.png mostra o lobby livre.
Tesseract não reconheceu CREATE/SETTINGS/AVATAR desenhados como sprites,
reproduzido localmente com Tesseract Ubuntu24 (inclusive3×/gray/threshold).
Adicionar observador visual para esses botões, START e placas SOLO/JEWEL.
Templates vêm dos PNGs/catálogos ativos, incluindo somente estados habilitados;
procurar no screenshot inteiro em escalas do canvas. Não inferir posições de
clique pelo layout: a correspondência dos pixels deve localizar o alvo.
Usar diferença quadrática normalizada/alpha, erro máximo0,04, juntar somente
detecções sobrepostas e recusar duplicatas separadas. O texto comum continuaOCR.

Experimento no screenshot real: CREATE0,00673 e AVATAR0,00679; melhor alvo
errado0,118/0,114. SETTINGS0,02683, próximo alvoerrado0,215. Fixture preserva
render real CI/API36; testes recusam alvo ausente, duplicado e tela escurecida.
OpenCV headless4.12.0.88 + NumPy2.2.6 travados, só automação/fora do APK.
Validar fluxo inteiro com Tesseract Linux no AVD local antes do próximo push.

Run119 macOS terminou com sucesso. Windows completou regras/cenas/partidas,
mas Python recusou a comparação literal do alias temporário RUNNER~1 com
runneradmin. O teste agora resolve o caminho como a implementação; nenhuma
regra de jogo ou gate foi removido.

Tesseract Ubuntu24 também exige gray/BICUBIC3× para ler CAMERA de8px; RGB3×
não resolveu. O observer conserva captura/OCR brutos e derivados, converte
caixas TSV de volta aos pixels originais e continua recusando ambiguidade.
A loja exige ausência dos controles CREATE/SETTINGS: GOLD/CASH sozinho podia
aceitar o quadro anterior do lobby. Testes cobrem essa transição e reprojeção.
Checkout reduzido inclui os catálogos/PNGs, com teste das seis famílias.
Automação117/0 em89,278s concorrendo com AVD/softwareGL; Ruff/actionlint/diffOK.
Fluxo Linux completo e CI do novo SHA permanecem pendentes até resultado real.

O fluxo estrito revelou Back duplicado após a loja real. APK temporário de
rastreio confirmou dois callbacks para uma única tecla: entrada14729ms/shop,
fim14857ms/lobby, segunda entrada14857ms/lobby. JNI `GodotLib_back` e
`AndroidInputHandler::process_key_event` emitem GO_BACK por caminhos distintos.
O gate anterior começava antes de reconstruir o lobby; uma transição lenta
pode consumir sua janela300ms. Reproduzir com leave_shop400ms no teste de cena.
Manter a janela300ms, mas renovar o relógio ao concluir a navegação, cobrindo
trabalho síncrono e o callback já enfileirado. Remover rastreio do APK final.

Reprodução RED27/2; fix GREEN28/0. Faixa8suítes787checks PASS, acesso host
permitido à CA do macOS. Rodada sandbox anterior teve zero assertivas falhas,
mas ERROR ambiental de CA; não foi contada como gate verde. Rastreio removido.

O fluxo v3 chegou à pausa com câmeraON/OFF, mas OCR não leu o OK raster.
Adicionar sétimo template: recorte do NativeOptionOK original, fallback
pixel-idêntico validado por ClassicBattleOptionsArt, canvasHUD800×500.
Positivo erro0,02146, abaixo do mesmo limite0,04; estado desabilitado recusado.
O gate composto ainda exige texto Configuration/Sound/etc observado na tela.
Separador entre OCR bruto e gray impede compor CAMERA/ON entre duas leituras.
Automação final119/0 em17,857s, Ruff/actionlint/diffOK. Candidato final e174f1dc
reexportado/verificado; fluxo completo Linux v4 em andamento antes do push.

v4 passou pausa/OK/Back/Home; Resume aparecia corretamente, mas Tesseract em
imagem inteira (psm3/6/11/12, RGB/gray3×) retornou vazio. Região clara detectada
pelos pixels + gray/binary80/padding branco leu Resume. Fallback limitado ao
pattern de retomada: componentes claros retangulares são apenas candidatos;
OCRpsm7 precisa reconhecer o texto e fornecer a caixa, convertida por escala e
origem. Nenhum candidato, texto ausente ou alvo ambíguo não autoriza clique.
Fixture real cobre região movida/reprojeção/ausência de texto.121testesCI/17,909s
PASS; Ruff/actionlint/diffOK. Fluxo completo v5 ainda em andamento neste registro.

## Fechamento local — evidência vigente

v5 expôs variação do OCR com o fundo atrás de CAMERA. Detectar bordas fechadas
dos controles, recortar o interior e exigir legendaOCR após contraste resolveu
OFF/ON nos dois fundos reais. Candidatos não autorizam clique sem texto; cache
limitado usa somente hash de pixels binários idênticos, não estado do jogo.
Regressão cobre controles movidos e espaçamento de glifos em duas linhas.
Revisão encontrou consultaOFF aceitandoON; corrigida com fullmatch no locator
e presençaCAMERA/ausênciaON no gate final. Captura pode preservar legendaON.

- Automação final123/0 em18,430s; Ruff/actionlint/diff aprovados.
- Revisão independente semP1/P2 após resolver a consultaOFF.
- APK final e174f1dc63e8072a5918330ec981162e9cec8ac9a61eb19399fc11abb573f0cc:
  assinatura/alinhamento16k/recursos verificados, ARM64/API36,1280×800/160dpi.
- FluxoLinux/TesseractUbuntu24 v6 completo PASS: loja real/perfil/IME/SOLO/JEWEL,
  câmeraON/OFF, pausa/Back/Home/retomada explícita. Relatório candidate-ui-linux.json.
- A rodada v6 precede somente o endurecimento final da consultaOFF. Probe do
  observer final com as capturas reais: OFF aceito, ON recusado, hash do observer
  em strict-camera-state.json;123testes incluem essa regressão. CI executará
  novamente o fluxo completo no SHA final, nas APIs36/24.
- Pan foi entregue e ON continuou visível; deslocamento do mundo não comprovado.
  Timer do jogador não foi lido nessa rodada: carga não tentada/tiro não provado.
  Multitouch, áudio e desempenho físico permanecem na issue56.

Todas as tentativas interrompidas acima são histórico; somente os resultados
explicitamente completos contam como PASS. Gates remotos e merge/main pendem.

## Run121 — custo do observer (REQ-ANDROID-V1/A8)

APK e diagnóstico Linux/API36 passaram; candidato foi exportado/inspecionado.
O step falhou em enhanced_ocr(shop): Tesseract excedeu30s no frame3×.
A ausênciaCREATE/SETTINGS já é verificada por pixels e GOLD/CASH estava lido;
ampliar a imagem nesse caminho era redundante. Priorizar regiões/controles
antes da ampliação total, mantendo todos os predicados positivos/negativos.
Limitar OpenMP do OCR e OpenCV a1worker para reduzir concorrência com softwareGL;
timeout30s e falha explícita preservados. Não alterar APK nem regras.
Reproduzir com teste que recusa ampliação redundante e verifica env do processo.
BenchmarkUbuntu24/2CPUs no PNG exato: padrão0,706s vs1thread0,582s, saída idêntica.
O timeout não reproduziu nesse host; contenção no runner é inferência, não prova
local. Orientação oficial: https://tesseract-ocr.github.io/tessdoc/FAQ.html

RED2falhas/1erro → GREEN125testes/16,638s. Ruff/actionlint/diff aprovados.
Replay no observer final do frame exato do CI: lobby recusado como loja,
enhanced_ocr não chamado,1,586s. ProbeOFFaceito/ONrecusado preservado; hash em
strict-camera-state.json. Comparação de threads em ocr-thread-benchmark.json.

## Run122 — teclado do AVD (REQ-ANDROID-V1/A8)

OCR passou loja/Back/configurações. Falha foi IME sem foco após toqueNick.
AVDAPI36 era gerado com hw.keyboard=yes; avdmanagerAPI24 também pode gerar yes.
Reprodução controlada no mesmo APK e174/AVD: teclado físico yes → campo com
caret/foco, mInputShown=false e mServedView=GodotGLRenderView, mesmo permitindo
show_ime_with_hard_keyboard. Reboot mudando somente hw.keyboard=no → mesmo
toque abriu IME/mInputShown=true e GodotEditText/EditableInputConnection.
Normalizar a configuração gerada das duas APIs para touch/keyboard=no, sem
chaves duplicadas de tamanho/teclado; preservar ABI e demais dados do SDK.
Não alterar o jogo, timeoutIME15s nem requisito de conexãoGodot. Persistir o
último dumpsys no artifact quando essa espera falhar, para diagnóstico real.
Regressões RED2falhas em8testes de ferramentas antes do ajuste.

GREEN126testes/17,928s, Ruff/diff aprovados e revisão semP1/P2. Dados da
comparação em ime-keyboard-mode.json. APK/runtime e174 não foram alterados.

## Run123 — periférico PC x86 adicional

O AVD com hw.keyboard=no ainda reporta Configurationqwerty/v/v no Linux/x86,
mServedView=GodotGLRenderView, sem conexãoIME. Isso sucede a hipótese inicial
de que só hw.keyboard explicava o runner. MesmoEmulator37.3.9 verificado no
Mac/ARM mantémnokeys com o perfil sem teclado; os outros defaults não reproduzem.
Revisão nativa do ELFpinado(SHA256590eb33800b1b0e29464fd4d6d6c28aa6a9f38469aa24ddd409083cd4579085b)
encontrou i8042 criado em0x88ef06–0x88ef15 no caminhoPC, sem consultarhw.keyboard.
O GodotEditText recusa showKeyboard quando Android anuncia teclado físico.

Experimento restrito aos AVDs x86 das APIs24/36: acrescentar ao kernel
i8042.nokbd, que impede criar a porta do tecladoPS2, mantendo touch/ADB/IME.
O loaderAndroid concatena -qemu -append ao cmdline gerado, sem substituí-lo.
Registrar config.ini/hardware-qemu.ini, /proc/bus/input/devices, dumpsysinput e
/proc/cmdline em cada boot. Repetir o mesmo gateIME15s/focoGodot; não tratá-lo
como corrigido antes da execução remota. APK/jogo seguem intactos.

Fontes primárias:
- https://android.googlesource.com/kernel/common/+/android-mainline/Documentation/admin-guide/kernel-parameters.txt
- https://android.googlesource.com/platform/external/qemu/+/refs/heads/emu-32-release/android-qemu2-glue/main.cpp
- https://raw.githubusercontent.com/godotengine/godot/4.7.2-stable/platform/android/java/lib/src/main/java/org/godotengine/godot/input/GodotEditText.java

RED2erros → GREEN126testes/15,281s; Ruff/diff e revisão aprovados como
experimento. Resolução e preservação efetiva dos bootargs aguardam o runner.

## Run124 — coleta de proc opcional

BootAPI36 com i8042.nokbd chegou a sys.boot_completed. Config efetiva confirma
hw.keyboard=false, mas a nova coleta cat/proc/bus/input/devices retornou1 e
interrompeu antes do diagnóstico/APK. Essa leitura é observabilidade adicionada,
não gate de produto. Registrar stdout/stderr/returncode ou timeout das coletas
opcionais e continuar; manter getprop, desbloqueio, instalação, logs do app e
IME/foco estritos. Debuginit do emulador registra cmdlinegerado sem depender
de acesso a/proc. Não foi possível afirmar efeito do parâmetro no gateIME ainda.

Regressão da recusa de leitura RED1erro/9testes → GREEN127/15,220s no conjuntoCI.
Ruff/diff aprovados. Nenhuma assertiva de produto foi omitida ou flexibilizada.

## Run125 — confirmação de transições da pausa

PS2config passou: cmdlinegerado mantém argumentos e incluii8042.nokbd; único
tecladoalfabético no dumpsysinput é Virtual(-1). O candidato passou IME/foco,
perfil/loja eSOLO/câmera/pausa. Falhou emforeground-confirmed, depois deRetomar.
ScreenshotResume mostra batalha semConfiguration ao fundo; quadro solo-pause
é pixel-idêntico ao popup anterior de touch-pause-visible. O teste enviavaOK e
Back consecutivos, aceitando o popup antigo como nova pausa; oBack podia fechar
esse popup ainda aberto. Validar ausência do OK nativo e presençaCAMERA depois
de fechar opções, antes do próximoBack; fazer o mesmo após fechar na retomada.
O Godot mapeiaAKEYCODE_BACKparaKEY_BACK, nãoESC; não mudar navegação do jogo.
A nova regressão usa dois frames reais: popup antigo e batalha sempopup.

REDhelperausente → GREEN128testes/16,290s. Replay comTesseractLinux dos PNGs
exatos do run125: dois frames lidos, popup antigo recusado e batalha semOK
aceita em10,884s; dados em popup-transition.json. Jogo/APK inalterados.

## Run126 — fluxo API36 aprovado, consulta ADB transitória no boot API24

O candidato0.25.0 passou o fluxo completo API36 no runner Linux/x86_64:
loja, IME/foco, perfil, SOLO/JEWEL, câmeraON/OFF, pausa/Back e Home/Resume.
Relatório integral em candidate-ui-ci-api36.json, com SHA e limites de ações
não comprovadas. O gateAndroid ainda falhou: primeira consulta getprop na
API24 expirou em15s, antes do orçamento de boot300s; sem fatal/panic no log.

Tratar TimeoutExpired apenas da leitura sys.boot_completed como estado ainda
não pronto e continuar no mesmo limite300s, com consultas15s e intervalo2s.
Não repetir desbloqueio/input nem ignorar saída do emulador. Regressões cobrem
leitura transitória seguida de sucesso/desbloqueio único e timeouts persistentes
com encerramento no prazo original. RED2erros → GREEN130testes/16,111s; Ruff/diff
aprovados. Fluxo API24 e cinco gates do novo SHA ainda pendentes.

## Run127 — diagnóstico do guest API24

O retry preservou o orçamento e expôs a falha persistente de inicialização: API24
não conclui em300s. API36 passou novamente. O log de host/debuginit não captura
kernel ou logcat do guest, portanto não comprova a causa. Acrescentar apenas
-show-kernel e -logcat *:W para preservar esses dados no artifact existente;
não alterar RAM, imagem, backend, prazo ou gate.11testes da ferramenta aprovados.
macOS foi cancelado por falta de capacidade do runner hospedado, segundo as
anotações oficiais, e precisa reexecução no SHA final.

## Boot do Android 7 no run 129

O candidato passou na API 36. Na API 24, o console serial registrou aos 0,76 s
uma página inválida com PFN 0x12ec01 durante a alocação DMA do framebuffer
goldfish. Com 4096 MiB de RAM, o mapa do PC virtual colocou 1 GiB acima da
fronteira de 4 GiB. Aos 12,7 s houve kernel panic em goldfish_dma_mmap ao
iniciar SystemUI. O transporte ADB ainda reportava device, mas consultas de
propriedades e Logcat expiraram. O APK ainda não tinha sido instalado.

O próximo ensaio varia apenas a RAM do AVD legado para 2048 MiB, permitindo
que o QEMU mapeie toda a RAM abaixo da janela PCI. O gate requer o boot e o
fluxo completo do candidato. [Execução com as evidências originais](https://github.com/guichafy/gunbound-recomp/actions/runs/44202553113/job/134460785386).

Com 2048 MiB a API 24 concluiu o boot no run 130. O mesmo candidato abriu loja
e configurações, aceitou o apelido Android42 e fechou o teclado. A captura
save-profile.png mostra o botão Save changes e o nome editado. O OCR da tela
inteira perdeu o rótulo do botão amarelo. Reaproveitar a leitura de contraste
dos botões claros permitiu identificar uma única ocorrência de Save changes
no quadro real, em (950,688), com 105×16 pixels, usando o Tesseract Linux.
O smoke continua exigindo salvar e reabrir o aplicativo para provar persistência.

O run 131 passou edição, persistência, SOLO e chegou à retomada de JEWEL na
API 24. O último PNG tinha cabeçalho e dimensões válidos, mas CRC incorreto
em IDAT. A mesma imagem falhou com Pillow e libpng/Tesseract Linux.
O observador agora verifica o PNG antes de enviá-lo ao OCR, preserva as
capturas inválidas e tenta no máximo três leituras da tela. Só uma captura
válida pode satisfazer a asserção. O teste cobre corrupção transitória e persistente.


## Confirmação do perfil após o teclado no Android 7

No job `136045548775` da main (`9f042861`), a instalação e o fluxo de lobby
passaram. Depois de fechar o teclado, o Android 7 informou `mInputShown=false`
antes que a tela de Settings voltasse ao tamanho normal. O OCR encontrou
Salvar na captura comprimida, em torno de `(817,339)`. Quando o toque foi
entregue, o botão já estava em torno de `(1003,696)`. O frame `profile-saved`
ainda mostrava `Piloto` no lobby e `Android42` no campo da janela. Após
reabrir o app, `profile-persisted.png` era idêntico a `lobby.png` inicial
(SHA-256 `ce6bad56bc91f6e4eb89aac1857250fa2c4b8efeb61d95629d6f931aae186372`).

O smoke registra o retângulo de Salvar antes de abrir o teclado. Depois de
Back, aguarda o mesmo botão no layout restaurado e toca uma vez no ponto
observado. A confirmação de perfil exige o apelido via OCR e o botão CREATE
nativo no mesmo frame, no primeiro salvamento e nos três relançamentos. O
reconhecedor rejeitou os frames arquivados com Settings aberto e reconheceu
o lobby nas capturas válidas das APIs 24 e 36. A verificação de persistência
continua após `am force-stop` no mesmo APK instalado.

Duas regressões cobrem a geometria deslocada e a tentativa de confirmar o
rascunho com o formulário aberto. A suíte local de automação Android passou
com 85 testes. [Falha original](https://github.com/guichafy/gunbound-recomp/actions/runs/44662854505/job/136045548775).

O job `136069711353` confirmou `Android42` após a reabertura inicial e após
SOLO no Android 7. Na etapa seguinte de JEWEL, um frame com Eletricidade
quebrou o contorno legível do botão Pause. O frame de câmera imediatamente
anterior ainda continha o botão e OCR `PAUSE`. O smoke passa a observar
frames novos por um intervalo limitado antes do toque e confirma a abertura
das opções em seguida. A regressão exige um único toque no alvo observado
após a primeira leitura falhar. [Evidência do job](https://github.com/guichafy/gunbound-recomp/actions/runs/44670233215/job/136069711353).

## Carga no smoke da API 24

No [job 152278407682](https://github.com/guichafy/gunbound-recomp/actions/runs/49467030727/job/152278407682)
da main em `e5bc5bfc`, a API 36 passou. A API 24 parou no SOLO antes
do gesto. Em `solo-timer.tsv`, o texto `9,4` em (1151, 210) fica sobre
a coluna de eletricidade, abaixo do relógio. O observador interpretou
esse ruído como evidência de turno. Na segunda captura, PASS aparece,
mas o OCR de tela inteira devolveu `vas}` e a leitura ampliada também
falhou. A busca por contraste estava restrita a outros controles.

Plano de correção de REQ-ANDROID-V1 em três passos.

1. Reproduzir a exceção com os PNGs e TSVs de `android-evidence`.
2. Exigir um único PASS ou PASSAR e observar o marcador de carga no
   mesmo quadro, respeitando o estado habilitado e o limite de 25 s.
3. Conferir os dois níveis de API, alvos ausentes, duplicados e desativados,
   além da entrega única do gesto e da propagação de erros ADB.

### Resultado local

O replay com os TSVs originais reproduziu a exceção. A nova leitura por
contraste reconheceu PASS no recorte da API 24 com 96% de confiança.
O contorno do botão delimita a busca pelo ponto adjacente conforme
`TouchControls.regions`. A posição do gesto vem do ponto medido.
As cores `UI.CREAM` e `UI.MUTED` distinguem os estados em `game.gd`.
Se a última observação mostrar o controle desabilitado ao fim da espera,
o relatório registra `not-attempted`. Alvos ambíguos, uma última leitura
ilegível ou uma autorização expirada falham antes do gesto.

Com Tesseract local, as 11 capturas da API 24 e 24 da API 36 com controles
visíveis coincidiram com a cor observada no centro do ponto. O mesmo
ocorreu nas duas fixtures do repositório. Em quatro replays individuais
(`solo-timer` e `solo-charge-anchor` da API 24, `solo-timer` e
`jewel-timer` da API 36), o ADB simulado recebeu exatamente um gesto de
3.500 ms em (1219, 726). A reprodução local não confirma o disparo ou
o fluxo completo do APK em emulador. O jogo e a configuração do workflow
permanecem inalterados.
