# Oráculo das regras de turno

Executa no Unicorn as funções do cliente que decidem faixa de mira, itens,
escudo, EMP, Vida e Bunge. Usa o carregador de `shot_damage_audit`. Unicorn não é
dependência do jogo nem do CI.

```sh
python tests/tools/turn_rules_oracle/generate.py
```

Precisa do PE e do `characterdata.dat` fixados em `.tools/gunbound-client/`. O
resultado vai para `tests/fixtures/turn_rules_native.json`. Nenhuma regra do
Godot é importada. Contrato em [TURN_RULES](../../../docs/sdd/TURN_RULES.md).
