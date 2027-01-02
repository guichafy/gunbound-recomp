# Otimização do CI e estratégia de testes — Pacote A + B

Plano aprovado pelo usuário em 01/01/2027 para REQ-01/32/45/52 e
REQ-ANDROID-V1 ([ADR-187](DECISIONS.md)).

## Diagnóstico medido (PR #111 / PR #110)

No [PR #111](https://github.com/guichafy/gunbound-recomp/pull/111) (run
`53188256155`), o CI durou ~40 minutos de parede e consumiu ~230 minutos de
runner em 15 jobs:

1. `group 0` serializava 464 `--check-only` (~3,6–3,9 min) e 155 suítes
   (~15,5–18,9 min) num único worker enquanto 2–3 núcleos ficavam ociosos.
2. `predict_shot` copiava `Terrain.cells` + `native_cells` (~3,9–4,8 MB) a cada
   célula da grade da CPU (~300–550× por turno; ~1,5 GB por turno e >100 GB em
   partidas longas como `seed 81`, 645 s no Windows). `stamp_tilt` e
   `settle_actors` repetiam varreduras de terreno em ticks sem alteração, e
   `Terrain.generate`/`enable_native` refaziam 1 milhão de iterações GDScript em
   arenas procedurais de teste.
3. Sem cache de `.godot/imported` nem `.tools/cache`, os 4.868 recursos
   (1,11 GB) eram importados do zero 13 vezes por PR (~3,5–5,4 min/runner) e
   ~3,2 GB de binários/SDK/imagens Android eram baixados em toda execução.
4. Toda a simulação determinística (103 partidas, suítes puras e auditoria
   LZHUF de XFS em Python) rodava em duplicidade em `windows-2022` e `macos-15`,
   disparando 5 runners macOS simultâneos (fila observada de 13 min) e
   bloqueando o pacote Windows pela barreira global `needs: match-groups`.
5. O job Android rodava build de dois APKs (~700 MB cada), boot API 36,
   diagnóstico, UI API 36, boot API 24 e UI API 24 em série no mesmo runner
   (~24–27 min), subindo ~1,44 GB de APKs e ~225 MB de evidências mesmo em
   sucesso.

## Arquitetura do Pacote A + B

### Camada A — Engenharia pura (sem redução de cobertura)

1. **Simulação e terreno (`scripts/terrain.gd`, `scripts/flight_snapshot.gd`, `scripts/match.gd`):**
   - `Terrain.collision_copy()` marca `_is_snapshot = true`.
   - Em `Match.predict_shot()`, quando `self.terrain._is_snapshot` está ativo
     (100% das buscas da CPU em `CpuPlanner` e `CpuTactics`, sobre o snapshot
     privado da thread), `FlightSnapshot.capture_for_prediction(self)` reutiliza
     `self.terrain` sob `begin_undo()` / `rollback_undo()`, registrando apenas
     os bytes efetivamente removidos por `carve`/`carve_native` e restaurando
     `cells`, `native_cells`, `revision` e `first_solid_y` antes de retornar.
     Chamadas sobre o modelo vivo (`_is_snapshot == false`) preservam a cópia
     independente.
   - `stamp_tilt()` e `settle_actors()` pulam varreduras redundantes quando
     `terrain.revision` e o estado de posição/vida/espera dos atores não
     mudaram.
   - `Terrain.generate()` / `enable_native()` cacheiam a arena procedural padrão
     (`procedural_cache`), usam caminho rápido para máscaras vazias e
     `load_map()` cacheia o recorte visual por `(map_id, Art.enabled)`.
2. **Executor e Python (`scripts/ci/check.py`, `tests/support/parse_check.gd`, `scripts/gunbound_xfs.py`):**
   - `parse_check.gd` valida sintaxe/compilação de lotes de `.gd` por processo
     Godot (com fallback individual `--check-only` em caso de erro).
   - `group 0` distribui as suítes Godot pelos `workers` disponíveis, mantendo
     em lanes sequenciais somente os três pequenos grupos que compartilham
     caminhos em `.tools/` (`i18n`, `android-v1`, `missing-shop-directory`).
   - `python_lane` executa `test_ci_*.py` sob `coverage run --branch --source=scripts/ci`
     e os testes de assets (`suites.txt` `.py`) em paralelo com
     `ProcessPoolExecutor`, sem instrumentação de cobertura.
   - `gunbound_xfs.py` cacheia `read_toc` por arquivo `(path, mtime_ns, size)` e
     otimiza referências locais no laço de `LZHUF.decode()`.
3. **Cache e paralelismo Android (`scripts/ci/android_tools.py`, `.github/workflows/desktop.yml`):**
   - `actions/cache` (fixada por SHA) para `.godot/imported`, `.tools/cache`
     (com verificação criptográfica mantida em `bootstrap.py` e
     `android_tools.py`) e binário `actionlint`.
   - `android_tools.py --emulator --api {24,36}` instala somente a system image
     da API necessária em cada runner; `android-build` não baixa emulador nem
     system images.
   - Fan-out paralelo: `android-build` → `android-smoke-api36` ∥
     `android-smoke-api24` → `android` (`Build and smoke Android candidate`),
     subindo somente `candidate.apk`, `candidate.inspection.json` e os dois
     relatórios no artefato de candidato e preservando evidências completas de
     OCR somente em falha (`if: failure()`).

### Camada B — Estratégia de plataformas

1. **PR (`desktop.yml`):**
   - `automation` e `version` iniciam em paralelo.
   - `test-groups` roda os 5 grupos completos (464+ parses, todas as suítes
     Godot, todos os testes Python + cobertura, `test_performance` e as 103
     partidas) em `ubuntu-24.04`.
   - `verify-tests` valida a união dos 5 relatórios Linux (`match_groups.py linux --verify --no-import`).
   - `desktop` (`Test, build and smoke (macos)` e `Test, build and smoke (windows)`)
     roda em paralelo com `test-groups`, executando as suítes sensíveis a
     plataforma (cena, login local, conforto/janela, áudio, LAN, `test_shop_audit`,
     `test_ci_smoke`, `test_performance`, reprodutibilidade de áudio), o
     empacotamento nativo, assinatura/arquitetura e o `smoke.gd` completo no
     pacote extraído.
   - `lint` (`Lint and automation tests`, required check) exige sucesso de
     `automation`, `version`, `verify-tests`, `desktop` e `android`.
   - A `main` mantém `verify_merge.py`, `promote.py`, `android-acceptance` e
     `publish.py` com os mesmos 5 nomes de jobs verificados.
2. **Nightly (`desktop-nightly.yml`):**
   - Execução diária agendada (e manual via `workflow_dispatch`) rodando os 5
     grupos completos com as 103 partidas em `macos-15` e `windows-2022`.

## Trade-offs aceitos

- As 103 partidas longas e as suítes puras determinísticas executam uma vez em
  Linux no PR e em macOS/Windows no workflow noturno, em vez de três vezes em
  todo PR. A balística crítica usa aritmética inteira 24.8, e o `smoke.gd`
  nativo mais as suítes sensíveis a OS continuam obrigatórios em macOS e Windows
  em todo PR.
- No PR, `desktop` pode construir pacotes em paralelo aos testes Linux; qualquer
  falha em `test-groups` ou `verify-tests` reprova o check obrigatório
  `Lint and automation tests`, impedindo merge e promoção na `main`.
- Evidências pesadas de OCR Android (`android-evidence`, ~225 MB) sobem apenas
  em falha; relatórios JSON de inspeção e smoke permanecem nos artefatos de
  sucesso.

## Critérios de validação

- **Local (leve):** `test_ci_*.py`, testes Python de XFS/assets compatíveis sem
  binário externo, `actionlint` em ambos os workflows, checagem sintática Python
  e revisão estática GDScript.
- **CI (remoto, após autorização de push/PR):** medir tempo de parede real do
  PR, verificar cache hit no segundo run, validar as 103 partidas com
  otimização bit-a-bit contra o comportamento esperado, validar promoção na
  `main` e testar `desktop-nightly.yml`.

## Feedback de PR

Segunda rodada, ADR-190. No run 53226360277 o log do Windows registrou
`test_lan_scene` em 6min37s. O job falhou em 7min51s e o CI em 19min49s.

1. A. Testar anotações, resumo e status final com falhas de cena, importação e
   automação. Preservar os logs e o código de saída.
2. B. Usar os tempos Linux dos runs 53223124935, 53225615263 e 53226843062
   para dividir partidas. Antecipar regressões observadas, manter isolamento e
   aquecer importações pela main sem encher o cache com arquivos de distribuição.
3. C. Testar interrupção cooperativa das filas e verificar falhas da tentativa
   atual antes de etapas caras. Uma consulta indisponível mantém o trabalho.
   Relatório parcial, job pulado ou cancelado nunca libera o merge.
4. Conferir contratos de automação, lint e simulação com tempos gravados.
   Medir tempos reais, cache e diagnósticos no próximo PR autorizado.

### Simulação da fila Linux

Em cada run, distribuímos as durações registradas por quatro workers em
cada grupo, sem importação, fila de runners nem grupo 0. A maior duração
estimada caiu de 603 para 534 s, de 905 para 700 s e de 713 para 540 s,
respectivamente. As mesmas três execuções calibraram as medianas. Medir o
efeito total em outros PRs, incluindo a espera por Android e macOS.

### Verificação remota pendente

Comparar o horário da primeira anotação, o primeiro job vermelho e o fim do
run. Conferir se os jobs interrompidos indicam a origem no passo de consulta,
se os artefatos de falha continuam acessíveis e se o próximo PR sem troca de
assets recupera a chave gravada pelo nightly da main. Um PR verde exige os
cinco relatórios completos e todos os checks da ADR-187.
