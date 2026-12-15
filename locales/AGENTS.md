# Traduções da interface

- O catálogo `en.gd` usa a mensagem de origem em português como chave.
  [I18n](../scripts/i18n.gd) registra `en` e `pt_BR`. O idioma inicial é inglês.
- Preserve a ordem e os tipos dos marcadores de formato. Traduza a mensagem
  antes de interpolar os valores. Mantenha IDs, apelidos e texto digitado intactos.
- Ao trocar idioma, confira as telas já abertas e o valor salvo em
  `Options.language`. Preserve as preferências de perfis anteriores.

Execute `./scripts/check.sh test_i18n test_settings_i18n test_lobby_settings`.
