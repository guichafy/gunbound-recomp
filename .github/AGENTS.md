# GitHub Actions

[desktop.yml](workflows/desktop.yml) atende PRs para `main` e pushes em
`main`. Edições de título ou descrição e novos commits podem disparar
execuções distintas. Ao validar um PR, confira o SHA da ponta e a execução
mais recente desse SHA.

- Preserve os nomes dos checks de [main-protection.json](main-protection.json),
  a fila de publicação de `main` e a validação do candidato Android.
  O aceite físico ARM64 e a publicação têm condições próprias em `main`.
- O check obrigatório de lint agrega automação, versão, desktop e Android.
  O checkout de lint fica em `automation`. Na main, [verifique o merge](../docs/sdd/CI_RELEASE_MAIN.md)
  antes de empacotar e preserve os smokes dos binários publicados.
- Na main, `promote` reaproveita os pacotes do run do PR do próprio
  repositório. Não relaxe a conferência de árvore, versão e SHA-256 de
  `promote.py`; forks e o APK assinado continuam construídos na main.
- No PR, `match-groups` roda os testes desktop em cinco categorias por
  plataforma: comuns, JEWEL pares, JEWEL ímpares, mapas e seeds com clássicas. O job desktop só
  empacota depois de `match_groups.py --verify` aceitar a união. A antiga
  variável `DESKTOP_SPLIT_MATCHES` da [#78](../docs/sdd/MEDIA_CI_76_78.md)
  não é mais lida.
- Confira o checkout parcial de lint ao mudar arquivos usados por testes
  de automação. Mantenha as ações e dependências fixadas e as permissões
  restritas ao job que as usa.
- Valide título e histórico com `python3 scripts/ci/release.py --pr-title "TÍTULO"`
  usando o título real em Conventional Commits. Rode os
  [testes de automação](../scripts/ci/AGENTS.md), Ruff e actionlint com as
  opções do workflow. Preserve a verificação de concorrência em
  [test_ci_workflow.py](../tests/test_ci_workflow.py).
