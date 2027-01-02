# Executor, pacotes e verificação

O [limite de validação local](../../AGENTS.md#validação-local-leve-e-ci-do-github)
também se aplica a este módulo. Os comandos de execução paralela, cobertura
completa e desempenho abaixo são para o GitHub Actions.

- `check.py` compartilha descoberta, perfis temporários, limites de tempo e
  validação de logs com `scripts/check_local.py`. Use `MATCH_CASES` e
  `match_jobs()` como fonte dos casos. Em `group 0`, `parse_scripts()` usa
  `tests/support/parse_check.gd` em lotes paralelos (com fallback individual),
  suítes independentes rodam em paralelo respeitando `SERIALIZED_SUITE_GROUPS`,
  suítes Python de assets rodam em paralelo fora do `coverage` e
  `test_performance` roda isolado ao final. Use `--platform-suites` nos hosts
  nativos macOS/Windows do PR (ADR-187).
- O comando `python3 scripts/ci/check.py --workers 4` inclui importação,
  compilação, suítes, partidas e cobertura de automação Python.
  Confira `.tools/check-logs/report.json`, os casos e os logs individuais.
  A cobertura Python mede `scripts/ci`.
- `match_groups.py` divide os testes do PR (`linux`) e do nightly
  (`macos`/`windows`) em `CATEGORIES`: o grupo 0 tem parse, suítes, Python,
  cobertura e desempenho. O Linux distribui as partidas por tempo mediano
  e o nightly mantém as famílias da ADR-187. A união
  deve conter cada caso uma vez, com o mesmo SHA, plataforma, execução e
  tentativa (`--no-import` pula o import na etapa dedicada `verify-tests`).
  Preserve os bloqueios para falhas e relatórios ausentes. `balanced_plan`
  serve ao Linux e ao simulador histórico `compare_desktop.py`. Em PR, preserve
  o isolamento do token de `pr_guard.py` e os diagnósticos em curso (ADR-190).
- Em `package.py` e `smoke.gd`, teste o pacote extraído fora do checkout
  com perfil temporário. Confira o fluxo de sala, loading e JEWEL e os
  manifestos. Em `android_tools.py` (`--api`) e `android_package.py`
  (`--finalize` + `--ui-report-api24`), preserve a separação entre APK de
  teste e distribuição e o isolamento dos segredos em `android-build`.

Execute `python3 -m unittest discover -s tests -p 'test_ci_*.py'` com
as [dependências do CI](../../.github/requirements-ci.txt). Para mudanças no
smoke, rode também `./scripts/check.sh test_ci_smoke test_android_smoke`.
Veja as [regras do workflow](../../.github/AGENTS.md).
