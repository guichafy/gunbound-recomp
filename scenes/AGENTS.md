# Cena principal

`main.tscn` liga o nó raiz a [game.gd](../scripts/game.gd). A cena cria
as telas em execução. Confira `menu_screen.gd`, `loading_view.gd` e
`match_overlay.gd` antes de adicionar controles à árvore.

- A sala resolve as escolhas em `begin_loading`. Use `loading_config`
  para pilotos, equipamento, nomes e marcadores. A transição para a
  partida deve preservar o sorteio e o perfil capturados no Start.
- Preserve o caminho direto de `start_match()` usado pelos testes.
  Ao sair da tela, descarte buscas pendentes e referências a nós removidos.
- Teste pausa, retomada e retorno pelo Android quando alterar entrada.
  Mouse e toque precisam selecionar o mesmo ponto do mundo no JEWEL.

Execute `./scripts/check.sh test_scene test_match_loading test_jewel_maps_scene test_result_screen test_android_lifecycle`.
Os testes de cena devem usar perfis isolados.
