# Refazer arte em alta definição

As ferramentas estão em `assets/design/source/tools` e usam Python com Pillow,
NumPy e OpenCV (`.tools/venv`). Os arquivos de trabalho ficam em `.tools/arte`.

## Passos

1. Inclua a imagem em um grupo de `folhas.py`, com a grade real dos quadros.
2. `python3 folhas.py refs GRUPO` cria as referências, os pedidos e a fila.
3. `./fila.sh .tools/arte/fila_ui.txt 5` gera as folhas com o GPT Images pelo
   Codex CLI. A geração usa um serviço externo e o limite da conta do usuário.
4. `python3 folhas.py montar GRUPO` alinha, corrige a cor, devolve a
   transparência e atualiza `art.json`.
5. Copie as folhas aprovadas para `source/folhas` em WebP, com o pedido em `.txt`.
   Sem folha em `.tools/arte/gen`, a montagem lê as guardadas.
6. Importe o projeto e compare os dois modos no jogo.

Mapas: `mapas.py` e `montar_mapas.py`. Balanço dos avatares: `movimento.py`.
Depois de montar `hud_clima`, rode `folhas.py clima`. Depois de `liso`, rode
`folhas.py fonte`.

## Escolher o modo

| Imagem | Modo |
| --- | --- |
| Ilustração, ícone, botão ou carta | Geração alinhada |
| Dígitos, letras miúdas e placas | `liso`: ampliação suavizada do original |
| Moldura reta | Geração com linhas trazidas do original |
| Retrato com recorte ruim | `recorte`: silhueta da própria arte nova |
| Luz somada | Ampliação; não gere halo novo |

## Problemas já vistos

- Linhas tortas em moldura: aumente os limiares de `liso_do_original`.
- Borda comida: `sem_vazio` só deve mexer na faixa da borda.
- Miolo cinza ou vazado: o preto puro do cliente virou transparência. Use
  `tapa_furos` antes de gerar.
- Tremor em animação: não gere quadro a quadro. Use um desenho e o movimento
  medido no original.
- Símbolos trocados: refaça por ampliação ou por código.
