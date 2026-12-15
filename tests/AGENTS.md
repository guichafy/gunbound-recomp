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

Em checkout novo, prepare as dependências e importe o projeto com Godot.
`./scripts/check.sh test_match_sessions test_match_loading` executa suítes
específicas. `./scripts/check.sh --quick` omite as quatro famílias longas.
`./scripts/check.sh` inclui a compilação recursiva e as 103 partidas
atuais de regressão (13), elenco (16), mapas (44) e JEWEL (30).

O [executor paralelo](../scripts/ci/AGENTS.md) mantém os identificadores
de cada caso. Ao alterar as famílias, confira também a partição, os
relatórios e os critérios do workflow.
