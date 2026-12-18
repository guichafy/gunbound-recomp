# Simulação e apresentação

## Partida e participantes

- Use `MatchConfig.participant`, `MatchConfig.resolve` e `Match.start_config`
  ao criar simulações. `Match.start` mantém a API posicional das fixtures.
- Congele os dois pilotos, inventários, atributos, equipamentos, seed, estado
  do RNG, clima, abertura, mapa e spawns no Start. Preserve as ordens de
  sorteio documentadas no [contrato da #77](../docs/sdd/PARTICIPANTS_77.md).
- Use `model.is_cpu(index)` para tempo fixo, pausa durante busca e retorno
  automático JEWEL. Cada participante recebe seu próprio inventário.
- Encaminhe comandos da cena por `TurnActions`. Vincule sessão, ator, turno
  e sequência na emissão. Uma rejeição deve deixar o contador, os eventos e
  o RNG intactos. No JEWEL, o piloto em espera pode escolher o retorno
  durante a vez do adversário, uma vez por queda.

## Modelo, CPU e interface

- `match.gd` decide as regras e emite eventos. `turn_table.gd` centraliza
  a ordem e o custo usados pela agenda e pelo HUD. `match_mode.gd` trata
  as diferenças entre SOLO e JEWEL.
- Ao introduzir estado lido no voo, confira a cópia em `flight_snapshot.gd`.
  O worker de `cpu_planner.gd` só acessa seu plano e a cópia privada.
  Descarte conclusões obsoletas antes de sortear o erro de mira.
- `game.gd` coordena as telas e consome eventos. Mantenha a interpolação
  em apresentação. Compartilhe física e colisão entre tiro e previsão.
- Use a sessão do modelo em `Profile.award`. Preserve o resultado exibido
  em entregas repetidas e a possibilidade de repetir uma gravação falha.

Siga a [regra de validação local](../AGENTS.md#validação-local-leve-e-ci-do-github).
Escolha apenas a suíte curta afetada, por exemplo `./scripts/check.sh test_turn_actions`.
As [partidas completas](../tests/AGENTS.md) de combate ficam no GitHub Actions.
