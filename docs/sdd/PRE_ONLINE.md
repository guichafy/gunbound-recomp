# Manutenção antes do online

**Atualização de 15/12/2026.** A [migração de mídia e o experimento de CI](MEDIA_CI_76_78.md)
atualizam os caminhos históricos e ampliam a análise de desempenho abaixo.

Base local `117f412a`. Escopo de engenharia do treino offline. O online
continua para a próxima etapa.

## Plano e critérios de conclusão

1. Conferir a origem pelos manifestos e consumidores locais. Separar dados
   nativos autocontidos do diretório histórico, atualizar geradores,
   oráculos e os três presets e verificar os bytes. Manter os créditos,
   os fallbacks e os recursos importados com suas configurações.
2. Unificar a permissão de agir e encaminhar as ações de jogador e CPU ao
   modelo. Cobrir troca de turno, nova partida, entrada inválida, HUD e JEWEL.
3. Diagnosticar o caminho crítico no CI de referência e comparar a fila com
   as mesmas durações. Manter processos, isolamento, inventário, timeouts,
   cobertura e bloqueios de publicação. Testar falhas do executor.
4. Incorporar correções pequenas com regressão. Registrar trabalhos maiores
   em issues sem duplicar as existentes. Conferir modelos, cenas e automação.

## Origem dos arquivos

A pasta histórica reúne fontes diferentes. A classificação abaixo usa os
manifestos e o código deste checkout. O nome da pasta, por si só, não
determina a origem. A ADR-132 continua vigente.

| Origem anterior em `assets/openbound/` | Destino | Evidência e uso |
|---|---|---|
| `physics/` | `assets/classic/physics/` | Duas tabelas e `source.json` com endereços, tamanhos e hashes do PE. `ClassicBallistics` carrega antes da busca da CPU. |
| `{aduka,grub,lightning,mage/original}/combat_native.json` | `assets/classic/combat/<mobile>.json` | Quatro catálogos ligados ao SHA do executável pinado. Os importadores e os módulos do respectivo mobile usam o destino novo. |
| `classic/shot_timing.json` | `assets/classic/combat/shot_timing.json` | 48 registros com hashes de graphics.xfs, sound.xfs e GunBound.gme. Os WAV continuam nos caminhos internos do catálogo. |
| `weather/native_stage.json` | `tests/fixtures/miramo_native_stage.json` | Registro de stage.dat do Miramo. A partida já lê clima e faixas de `Maps` para os 22 lados. A variável estática sem leitor foi removida. O teste continua decodificando e comparando a fonte. |

Os presets de macOS, Windows e Android incluem os oito arquivos de dados
clássicos e excluem a fixture. `tests/test_classic_asset_manifest.py` valida
as fontes e os filtros, além da verificação de PCM. Os hashes pinados
ficam em `.github/ci-tools.json`.

A próxima migração precisa considerar caminhos montados em execução.
`ClassicSprite` usa a pasta do mobile para quadros e áudio, inclusive
`original/` no Mage e Bigfoot. `Maps.path`, `ClientWeatherAssets` e
`Sound` conservam fallbacks. `AvatarCatalog` mantém chaves de equipamentos
salvos. Os pontos de spawn históricos de Miramo e o crédito do código
herdado continuam identificados. Os avisos de distribuição estão em
`scripts/ci/package_common.py`. [Migração por família, #76](https://github.com/guichafy/gunbound-recomp/issues/76).

## Fluxo de entrada

**Atualização da #77.** A [configuração de participantes e os comandos por
sessão](PARTICIPANTS_77.md) substituem o contador contínuo descrito abaixo.
O restante desta seção registra a implementação anterior.

`TurnActions` recebe o ator e guarda o número sequencial local do turno.
`Match.begin_turn` incrementa esse número inclusive quando o mesmo modelo
é reiniciado. O contador de regras `total_turns` continua voltando a zero.
A cena associa a entrada ao evento de turno e a CPU a associa ao início da
busca. O worker só recebe o snapshot. `Match.can_act` valida ator, fase
e espera JEWEL. As regras de item, tiro, movimento, inversão de direção e
passe permanecem no modelo. O passe automático de quem aguarda retorno
continua interno. Mouse e toque compartilham a conversão do ponto de retorno.

Os controles recusam arma inválida, valores não finitos e deslocamento com
tempo não positivo. Somar duas entradas na mesma direção não dobra a
velocidade. O HUD atualiza a mira anterior quando o disparo é aceito.
A sala salva o apelido uma vez no caminho normal até a partida e pode
repetir a gravação após falha. A sala e a partida direta usam o mesmo
sorteio de Miramo, com uma chamada de RNG por lado na ordem anterior.

O identificador de turno vale só no modelo local. Autoria remota, ordenação,
deduplicação, configuração dos participantes e reprodução da partida exigem
um contrato próprio. Hoje um segundo humano no slot CPU herdaria o tempo
fixo da busca e a escolha automática de retorno.
[Separação dos participantes, #77](https://github.com/guichafy/gunbound-recomp/issues/77).

## Tempo de teste

Foi usado o [run 44870640904 da main](https://github.com/guichafy/gunbound-recomp/actions/runs/44870640904).
Duração aproximada dos jobs entre a primeira e a última linha de log.
O Android levou 29min14s. Windows foi o último a terminar.

| Plataforma | Job | Comando de testes | JEWEL no tempo acumulado das partidas | Fila simulada anterior | Fila simulada nova | Economia estimada |
|---|---:|---:|---:|---:|---:|---:|
| [Windows](https://github.com/guichafy/gunbound-recomp/actions/runs/44870640904/job/136744536117) | 77min24s | 75min18s | 54% | 4.327,7 s | 4.241,7 s | 86 s |
| [macOS](https://github.com/guichafy/gunbound-recomp/actions/runs/44870640904/job/136744536138) | 57min45s | 55min21s | 58% | 3.105,6 s | 2.999,9 s | 106 s |

Método reproduzível com os dois logs acima. A partir de `CI workers`,
reservar um worker até o fim das suítes comuns e outro até o relatório
de cobertura. Os tempos foram 1.462,530 e 707,439 s no Windows com quatro
workers, 953,595 e 282,304 s no macOS com três. Atribuir cada caso ao
primeiro worker livre e somar os segundos informados pelo executor.
Comparar o maior tempo das filas. A ordem anterior era regressões, elenco,
mapas e JEWEL. A nova é JEWEL, regressões, mapas e elenco. Manter o índice
de cada caso na família. A fila antiga reproduziu o observado com diferença
menor que um segundo. A simulação mantém as durações fixas e exclui importação,
`test_performance` isolado, build e publicação. Medir o efeito real no
próximo CI. O ganho nas plataformas paralelas não se soma.

O principal custo continua na simulação das partidas. Distribuir os casos
entre runners pode diminuir o tempo de espera e aumentar os minutos
faturáveis. [Experimento e critérios, #78](https://github.com/guichafy/gunbound-recomp/issues/78).

No desenvolvimento, `scripts/check.sh` delega a execução ao Python. O
inventário único fica em `tests/suites.txt`. Os dois caminhos compartilham
a descoberta de arquivos, a compilação recursiva, a validação de logs,
os perfis temporários e o timeout. O comando local continua sequencial.
Em uma comparação local com `test_classic_asset_manifest test_mage_weather_source
test_grub_evidence`, os mesmos 12 testes levaram 3,09 s com a espera por
segundos inteiros e 1,26 s com o novo executor. Amostra única durante a
regressão completa. Esse ganho local é independente da projeção do CI.

## Validação local

Godot 4.7.2, macOS arm64 e Python 3.12.12 com as dependências pinadas.
O bootstrap conferiu o TestClient local. A primeira importação no sandbox
reportou falha de certificados e de gravação das preferências do editor.
Os testes Godot seguintes usaram perfis temporários com acesso aos certificados
do macOS, sem override e sem afrouxar os critérios de falha.

- A rodada completa de `scripts/ci/check.py --workers 8` registrou 628,554 s,
  424 verificações de compilação, 147 suítes Godot, 93.051 assertivas, 103
  partidas e 268 testes Python sem falhas. O maior quadro medido em
  `test_performance` foi 8,571 ms. Os oito workers foram uma escolha local.
- A extração final do executor local, a remoção da leitura de clima sem
  consumidor e os ajustes de loading, spawn e entrada foram validados
  separadamente. Foram 21 suítes Godot com 19.689 assertivas, incluindo
  a repetição do teste de loading após corrigir uma declaração duplicada
  no teste. O conjunto Python final passou com 270 testes sem skips e
  cobertura de 65% de `scripts/ci`. Os cinco testes locais da CLI Ghidra
  também passaram em separado. Ruff e `git diff --check` passaram.
- Nos mesmos 103 casos das quatro famílias, os estados de abertura antes
  e depois de centralizar o sorteio foram idênticos. O probe registrou
  seed, RNG, mapa, modo, iniciativa, vento, atores, estado JEWEL e eventos.
  SHA-256 dos dois logs `69887317abf4682f29a94c18fba0987f5803f9fd122772d222422a006eb66c41`.
  Não houve segunda execução integral das 103 partidas após essa extração.
- Os nove arquivos realocados são idênticos aos bytes da base. O PCK
  temporário do preset macOS incluiu os oito recursos esperados e excluiu
  a referência de clima. Em diretório externo, o smoke validou lobby, sala,
  loja, 48 tiros, 66 casos de mapas e JEWEL nos 22 lados. Os avisos de PNG
  no harness vieram das comparações com arquivos de origem nos testes.
  O exportador registrou ADB indisponível. O smoke do PCK passou.
- Logs locais em `.tools/check-logs/report.json`, `.tools/focused-logs/`,
  `.tools/python-final/` e `.tools/maintenance-package/`. Sem execução
  remota, aparelho Android, cliente Windows, validação audiovisual humana
  ou geração de release.
