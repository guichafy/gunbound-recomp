extends RefCounted
## Cenário das telas de menu além do 4:3 (ADR-175). O fundo original tem
## 800×600; com "Novos gráficos" ligado, duas tiras continuam o mesmo desenho
## até a borda da janela. As telas não mudam de lugar nem de tamanho.
const Art = preload("res://scripts/design/art.gd")
const NATIVE := Vector2(800, 600)
## Largura nativa de cada tira: alcança telas de até 20:9.
const SIDE := 268.0
const FOLDER := "res://assets/hd/beta/art/cenario/"
const FILES := [FOLDER + "vila_esquerda.webp", FOLDER + "vila_direita.webp"]
## Telas com esse cenário que o jogo ajusta à janela; a loja ajusta sozinha.
const SCREENS := ["lobby", "menu", "loading"]
## Um véu de janela cobre também o que passa do palco.
const VEIL := Rect2(-1280, -800, 3840, 2400)

# Seguras aqui: o desenho guarda só o número da textura, não a própria.
static var _strips: Array = []

static func strips() -> Array:
	if not Art.enabled:
		_strips = []
	elif _strips.is_empty():
		_strips = FILES.map(func(file): return Art.side(file, Vector2i(int(SIDE), 600)))
	return _strips

static func available() -> bool:
	return not strips().is_empty() and null not in _strips

## Desenha as laterais de um palco 800×600 que está em `origin` com `factor`.
## `reach` é o retângulo visível: além da tira, a última coluna continua.
static func draw(canvas: CanvasItem, origin: Vector2, factor: float, reach: Rect2) -> bool:
	if not available():
		return false
	var wide := SIDE * factor
	var tall := NATIVE.y * factor
	var left := Rect2(origin.x - wide, origin.y, wide, tall)
	var right := Rect2(origin.x + NATIVE.x * factor, origin.y, wide, tall)
	# Um fio por baixo do palco: em escala fracionada a emenda não abre.
	canvas.draw_texture_rect_region(_strips[0], Rect2(left.end.x - 1, left.position.y, 3, tall), Rect2(SIDE - 1.0, 0, 0.5, 600))
	canvas.draw_texture_rect_region(_strips[1], Rect2(right.position.x - 2, right.position.y, 3, tall), Rect2(0.5, 0, 0.5, 600))
	canvas.draw_texture_rect(_strips[0], left, false)
	canvas.draw_texture_rect(_strips[1], right, false)
	if reach.position.x < left.position.x:
		canvas.draw_texture_rect_region(_strips[0], Rect2(reach.position.x, left.position.y, left.position.x - reach.position.x, tall), Rect2(0.5, 0, 0.5, 600))
	if reach.end.x > right.end.x:
		canvas.draw_texture_rect_region(_strips[1], Rect2(right.end.x, right.position.y, reach.end.x - right.end.x, tall), Rect2(SIDE - 1.0, 0, 0.5, 600))
	return true

## Janela mais larga que o palco 1280×800.
static func wide(window: Vector2) -> bool:
	return window.y > 0 and window.x / window.y > 1.6

static func veil(shade: ColorRect, everywhere: bool) -> void:
	shade.position = VEIL.position if everywhere else Vector2.ZERO
	shade.size = VEIL.size if everywhere else Vector2(1280, 800)
