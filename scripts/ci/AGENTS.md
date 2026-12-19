# Executor, pacotes e verificação

O [limite de validação local](../../AGENTS.md#validação-local-leve-e-ci-do-github)
também se aplica a este módulo. Os comandos de execução paralela, cobertura
completa e desempenho abaixo são para o GitHub Actions.

- `check.py` compartilha descoberta, perfis temporários, limites de tempo e
  validação de logs com `scripts/check_local.py`. Use `MATCH_CASES` e
  `match_jobs()` como fonte dos casos. Execute `test_performance` isolado.
- O comando `python3 scripts/ci/check.py --workers 4` inclui importação,
  compilação, suítes, partidas e cobertura de automação Python.
  Confira `.tools/check-logs/report.json`, os casos e os logs individuais.
  A cobertura Python mede `scripts/ci`.
- `match_groups.py` divide os testes do PR em `CATEGORIES`: o grupo 0 tem
  parse, suítes, Python, cobertura e desempenho; os outros, uma família de
  partidas cada. A união deve conter cada caso uma vez, com o mesmo SHA,
  plataforma, execução e tentativa. Preserve os bloqueios para falhas e
  relatórios ausentes. `balanced_plan` só serve ao simulador histórico
  `compare_desktop.py`.
- Em `package.py` e `smoke.gd`, teste o pacote extraído fora do checkout
  com perfil temporário. Confira o fluxo de sala, loading e JEWEL e os
  manifestos. Preserve a separação entre APK de teste e distribuição.

Execute `python3 -m unittest discover -s tests -p 'test_ci_*.py'` com
as [dependências do CI](../../.github/requirements-ci.txt). Para mudanças no
smoke, rode também `./scripts/check.sh test_ci_smoke test_android_smoke`.
Veja as [regras do workflow](../../.github/AGENTS.md).
