---
name: gunbound-design-system
description: "Use quando a tarefa envolver a arte ou a interface dos novos gráficos do Gunbound Recomp: refazer imagens em alta definição, criar ou mudar janelas, componentes, cores ou fontes, incluir mapa, item ou avatar novo, ou corrigir algo que só aparece com New Graphics (beta) ligada."
---

# Design system do Gunbound Recomp

Contrato: `docs/sdd/DESIGN_SYSTEM.md`. A versão está em `assets/design/tokens.json`.

## Regras

1. A tela nova é a mesma tela. Não mude composição, posição, texto ou tempo sem
   pedido do usuário.
2. Tudo fica atrás de `Options.new_graphics`. Desligada, o jogo é igual ao de antes.
3. Não altere nem apague originais, `.uid` ou `.import`.
4. Regra, colisão, CPU e perfil nunca leem a arte nova.
5. Refaça imagem que já existe; use componente só em janela desenhada por código.
6. Linha reta, moldura e canto arredondado vêm do original por código
   (`interface.py`), nunca da geração. Canto termina em transparência.
7. Menu ocupa a janela inteira com `Scenery`; véu de janela usa `Scenery.veil`.

## Desenhar

- Imagem: `Art.texture("res://assets/….png", nativa)`. O tamanho lógico é o da
  original; não multiplique recortes nem posições.
- Cores e medidas: `Tokens.color("destaque")`, `Tokens.space(3)`. Sem valor solto.
- Dica de botão: `ui.dica`, que não cobre o painel vizinho.
- Janelas: `Kit.shared()`. Os componentes estão em `scripts/design/kit.gd`.
- Quem guarda textura precisa ser recriado em `Game.sync_art`.
- Falha da original continua valendo: consulte a nativa antes da nova.

## Refazer ou incluir uma imagem

Siga [references/arte.md](references/arte.md). Uma imagem ativa sem versão nova
reprova `tests/test_new_graphics_assets.py`. Isente apenas o que o jogo não
desenha, com o motivo.

## Mudar o design system

Ajuste `tokens.json` ou `kit.gd`, suba `version` e registre a linha no histórico
de `docs/sdd/DESIGN_SYSTEM.md`. Valor corrigido sobe a correção; componente novo, a
menor; nome mudado ou removido, a maior. Recapture o catálogo com
`tests/capture_design_catalog.gd`.

## Validar

```sh
./scripts/check.sh test_new_graphics
python3 -m unittest tests.test_new_graphics_assets
```

Rode também a suíte da tela alterada. Compare os dois modos com
`tests/capture_new_graphics.gd` e `tests/capture_new_graphics_effects.gd`
(`-- off PASTA 1920` e `-- on PASTA 1920`; `2560x1440` testa tela larga), olhando texto, dígitos e bordas em
tamanho real. Execute um Godot por vez. A bateria completa fica no CI.
