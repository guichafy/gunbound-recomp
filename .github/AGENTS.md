# GitHub Actions

[desktop.yml](workflows/desktop.yml) atende PRs para `main` e pushes em
`main`. Edições de título ou descrição e novos commits podem disparar
execuções distintas. Ao validar um PR, confira o SHA da ponta e a execução
mais recente desse SHA.

- Preserve os nomes dos checks de [main-protection.json](main-protection.json),
  a fila de publicação de `main` e a validação do candidato Android.
  O aceite físico ARM64 e a publicação têm condições próprias em `main`.
- A fila desktop padrão executa todos os casos por plataforma.
  `DESKTOP_SPLIT_MATCHES` habilita o [experimento da #78](../docs/sdd/MEDIA_CI_76_78.md).
  O job experimental pulado é esperado quando a variável está desligada.
- Confira o checkout parcial de lint ao mudar arquivos usados por testes
  de automação. Mantenha as ações e dependências fixadas e as permissões
  restritas ao job que as usa.
- Valide título e histórico com `python3 scripts/ci/release.py --pr-title "TÍTULO"`
  usando o título real em Conventional Commits. Rode os
  [testes de automação](../scripts/ci/AGENTS.md), Ruff e actionlint com as
  opções do workflow. Preserve a verificação de concorrência em
  [test_ci_workflow.py](../tests/test_ci_workflow.py).
