# Testes e reprodução

- Cadastre suítes do jogo em [suites.txt](suites.txt) pelo nome sem extensão.
  Use um único arquivo `.gd` ou `.py` por nome. O executor de CI descobre
  os testes Python `test_ci_*.py` separadamente.
- Suítes Godot herdam `res://tests/support/suite.gd` e terminam com
  `finish(...)`. Mantenha perfil e opções isolados, inclusive em capturas.
  Preserve os arquivos `.gd.uid` e descarte nós, áudio e buscas ao encerrar.
- Use [test_match_sessions.gd](test_match_sessions.gd) como exemplo para
  repetir configuração, ações e passos do relógio em sessões distintas.
  Compare eventos, RNG, ordem, atores, máscaras e placar. Verifique também
  que comandos obsoletos não alteram o estado nem concedem recompensa.
- Preserve a origem das fixtures e dos oráculos. Registre a evidência
  antes de atualizar uma expectativa de física ou dano.

## Execução

Siga a [regra de validação local](../AGENTS.md#validação-local-leve-e-ci-do-github).
Use uma suíte curta por vez, por exemplo `./scripts/check.sh test_match_loading`.
Mesmo com `--quick`, a bateria continua extensa. Deixe a compilação
recursiva, as matrizes e as 103 partidas de regressão (13), elenco (16),
mapas (44) e JEWEL (30) para o GitHub Actions.

O [executor paralelo](../scripts/ci/AGENTS.md) mantém os identificadores
de cada caso. Ao alterar as famílias, confira também a partição, os
relatórios e os critérios do workflow.
