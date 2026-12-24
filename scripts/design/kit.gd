extends RefCounted
## Components of the design system (REQ-DS-2). Builds the theme once from the
## tokens. The first block keeps the call signature of `scripts/ui.gd`, so the
## shared windows get the new look without a second copy of their logic.

const Tokens = preload("res://scripts/design/tokens.gd")
const Boxes = preload("res://scripts/design/boxes.gd")
const Icons = preload("res://scripts/design/icons.gd")
const I18n = preload("res://scripts/i18n.gd")
const COMPONENTS := ["botao", "painel", "seletor", "deslizante", "interruptor", "campo", "lista", "cartao", "etiqueta", "barra", "janela", "aviso", "faixa"]

var INK := Tokens.color("tinta")
var CREAM := Tokens.color("texto")
var MUTED := Tokens.color("texto-suave")
var TEAL := Tokens.color("time-a")
var STEEL := Tokens.color("texto-suave")
var AMBER := Tokens.color("destaque")
var font: Font
var bold: Font
var display: Font
var theme: Theme

static var _shared = null

## One theme for the whole game: the boxes are baked once.
static func shared():
	if _shared == null:
		_shared = new()
	return _shared

func _init() -> void:
	font = _weight(int(Tokens.data.font.weights.normal))
	bold = _weight(int(Tokens.data.font.weights.forte))
	display = _weight(int(Tokens.data.font.weights.titulo))
	theme = _build_theme()

func _weight(value: int) -> FontVariation:
	var variation := FontVariation.new()
	variation.base_font = load(Tokens.data.font.file)
	variation.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): value}
	var system := SystemFont.new()
	system.font_names = PackedStringArray(Tokens.data.font.fallback)
	system.font_weight = value
	var others: Array[Font] = [system]
	variation.fallbacks = others
	return variation

# ------------------------------------------------------------------ boxes

## Named boxes. Every screen and the battle HUD draw with these.
static func style(name: String) -> StyleBoxTexture:
	var c := func(key: String, alpha: float = -1.0) -> Color: return Tokens.color(key, alpha)
	var m := Tokens.radius("m")
	var p := Tokens.radius("p")
	var g := Tokens.radius("g")
	var ink: Color = c.call("tinta")
	match name:
		"painel": return Boxes.box({"top": c.call("painel"), "bottom": c.call("painel-2"), "line": ink, "radius": g, "light": 0.35, "shadow": 6, "pad": Vector2(14, 12)})
		"painel-interno": return Boxes.box({"top": c.call("painel-2"), "bottom": c.call("painel-2").lerp(c.call("poco"), 0.45), "line": ink, "radius": m, "light": 0.18, "pad": Vector2(10, 8)})
		"poco": return Boxes.box({"top": c.call("poco").darkened(0.25), "bottom": c.call("poco"), "line": ink, "radius": m, "pad": Vector2(10, 8)})
		"poco-p": return Boxes.box({"top": c.call("poco").darkened(0.25), "bottom": c.call("poco"), "line": ink, "radius": p, "pad": Vector2(8, 4)})
		"janela": return Boxes.box({"top": c.call("painel"), "bottom": c.call("painel-2"), "line": ink, "radius": g, "light": 0.4, "shadow": 18, "shadow_alpha": 0.6, "pad": Vector2(24, 20)})
		"botao": return Boxes.box({"top": c.call("acao"), "bottom": c.call("acao-fundo"), "line": ink, "radius": m, "light": 0.45, "shadow": 3})
		"botao-foco": return Boxes.box({"top": c.call("acao").lightened(0.12), "bottom": c.call("acao"), "line": c.call("foco"), "radius": m, "light": 0.5, "shadow": 3})
		"botao-pressionado": return Boxes.box({"top": c.call("acao-fundo").darkened(0.25), "bottom": c.call("acao-fundo"), "line": ink, "radius": m})
		"botao-inativo": return Boxes.box({"top": c.call("inativo"), "bottom": c.call("inativo"), "line": ink, "radius": m})
		"principal": return Boxes.box({"top": c.call("destaque-topo"), "bottom": c.call("destaque-fundo"), "line": ink, "radius": m, "light": 0.8, "shadow": 4})
		"principal-foco": return Boxes.box({"top": c.call("foco"), "bottom": c.call("destaque"), "line": c.call("texto"), "radius": m, "light": 0.8, "shadow": 4})
		"principal-pressionado": return Boxes.box({"top": c.call("destaque-fundo").darkened(0.12), "bottom": c.call("destaque-fundo"), "line": ink, "radius": m})
		"perigo": return Boxes.box({"top": c.call("perigo"), "bottom": c.call("perigo-fundo"), "line": ink, "radius": m, "light": 0.4, "shadow": 3})
		"perigo-foco": return Boxes.box({"top": c.call("perigo").lightened(0.1), "bottom": c.call("perigo"), "line": c.call("foco"), "radius": m, "light": 0.5, "shadow": 3})
		"perigo-pressionado": return Boxes.box({"top": c.call("perigo-fundo").darkened(0.2), "bottom": c.call("perigo-fundo"), "line": ink, "radius": m})
		"cartao": return Boxes.box({"top": c.call("painel-2").lightened(0.06), "bottom": c.call("painel-2").darkened(0.12), "line": ink, "radius": m, "light": 0.2, "pad": Vector2(6, 6)})
		"cartao-foco": return Boxes.box({"top": c.call("painel").lightened(0.08), "bottom": c.call("painel-2"), "line": c.call("foco"), "radius": m, "light": 0.3, "pad": Vector2(6, 6)})
		"cartao-escolhido": return Boxes.box({"top": c.call("painel").lightened(0.1), "bottom": c.call("painel"), "line": c.call("destaque"), "line_width": 3, "radius": m, "light": 0.3, "pad": Vector2(6, 6)})
		"cartao-inativo": return Boxes.box({"top": c.call("inativo"), "bottom": c.call("inativo"), "line": ink, "radius": m, "pad": Vector2(6, 6)})
		"seletor": return Boxes.box({"top": c.call("painel-2"), "bottom": c.call("painel-2"), "line": ink, "radius": p, "pad": Vector2(10, 4)})
		"seletor-foco": return Boxes.box({"top": c.call("painel"), "bottom": c.call("painel-2"), "line": c.call("foco"), "radius": p, "pad": Vector2(10, 4)})
		"seletor-escolhido": return Boxes.box({"top": c.call("time-a").lightened(0.15), "bottom": c.call("time-a"), "line": ink, "radius": p, "light": 0.5, "pad": Vector2(10, 4)})
		"campo": return Boxes.box({"top": c.call("poco").darkened(0.25), "bottom": c.call("poco"), "line": c.call("acao"), "radius": p, "pad": Vector2(12, 6)})
		"campo-foco": return Boxes.box({"top": c.call("poco").darkened(0.25), "bottom": c.call("poco"), "line": c.call("foco"), "radius": p, "pad": Vector2(12, 6)})
		"etiqueta": return Boxes.box({"top": c.call("poco"), "bottom": c.call("poco"), "line": c.call("acao"), "line_width": 1, "radius": p, "pad": Vector2(8, 3)})
		"etiqueta-destaque": return Boxes.box({"top": c.call("destaque-topo"), "bottom": c.call("destaque"), "line": ink, "line_width": 1, "radius": p, "pad": Vector2(8, 3)})
		"barra": return Boxes.box({"top": c.call("tinta"), "bottom": c.call("poco"), "line": ink, "radius": 5, "pad": Vector2.ZERO})
		"barra-a": return Boxes.box({"top": c.call("time-a").lightened(0.25), "bottom": c.call("time-a").darkened(0.15), "line": ink, "radius": 5, "light": 0.5, "pad": Vector2.ZERO})
		"barra-b": return Boxes.box({"top": c.call("time-b").lightened(0.25), "bottom": c.call("destaque-fundo"), "line": ink, "radius": 5, "light": 0.5, "pad": Vector2.ZERO})
		"barra-sucesso": return Boxes.box({"top": c.call("sucesso").lightened(0.2), "bottom": c.call("sucesso").darkened(0.25), "line": ink, "radius": 5, "light": 0.5, "pad": Vector2.ZERO})
		"barra-perigo": return Boxes.box({"top": c.call("perigo").lightened(0.2), "bottom": c.call("perigo-fundo"), "line": ink, "radius": 5, "light": 0.5, "pad": Vector2.ZERO})
		"aviso": return Boxes.box({"top": c.call("poco"), "bottom": c.call("poco"), "line": c.call("destaque"), "radius": m, "shadow": 6, "pad": Vector2(16, 10)})
		"faixa-a": return Boxes.box({"top": c.call("time-a").lightened(0.2), "bottom": c.call("time-a"), "line": ink, "radius": p, "light": 0.5, "pad": Vector2(10, 4)})
		"faixa-b": return Boxes.box({"top": c.call("time-b").lightened(0.2), "bottom": c.call("time-b"), "line": ink, "radius": p, "light": 0.5, "pad": Vector2(10, 4)})
		"botao-circulo": return Boxes.box({"top": c.call("foco"), "bottom": c.call("destaque"), "line": ink, "radius": 11, "light": 0.6, "pad": Vector2.ZERO})
	assert(false, "Unknown design box: " + name)
	return null

func _build_theme() -> Theme:
	var result := Theme.new()
	result.default_font = font
	result.default_font_size = Tokens.size("corpo")
	var text := Tokens.color("texto")
	result.set_color("font_color", "Label", text)
	result.set_stylebox("panel", "Panel", style("painel"))
	result.set_stylebox("panel", "PanelContainer", style("painel"))
	for pair in [["Interno", "painel-interno"], ["Poco", "poco"], ["PocoP", "poco-p"], ["Janela", "janela"], ["Cartao", "cartao"], ["Etiqueta", "etiqueta"], ["EtiquetaDestaque", "etiqueta-destaque"], ["Aviso", "aviso"], ["FaixaA", "faixa-a"], ["FaixaB", "faixa-b"]]:
		result.set_type_variation(pair[0], "PanelContainer")
		result.set_stylebox("panel", pair[0], style(pair[1]))
	_button_type(result, "Button", "", ["botao", "botao-foco", "botao-pressionado", "botao-inativo"], "texto")
	_button_type(result, "Principal", "Button", ["principal", "principal-foco", "principal-pressionado", "botao-inativo"], "tinta")
	_button_type(result, "Perigo", "Button", ["perigo", "perigo-foco", "perigo-pressionado", "botao-inativo"], "texto")
	_button_type(result, "Seletor", "Button", ["seletor", "seletor-foco", "seletor-escolhido", "botao-inativo"], "texto")
	result.set_color("font_pressed_color", "Seletor", Tokens.color("tinta"))
	result.set_color("font_hover_pressed_color", "Seletor", Tokens.color("tinta"))
	result.set_font_size("font_size", "Seletor", Tokens.size("apoio"))
	_button_type(result, "Cartao", "Button", ["cartao", "cartao-foco", "cartao-escolhido", "cartao-inativo"], "texto")
	_button_type(result, "OptionButton", "", ["campo", "campo-foco", "campo-foco", "botao-inativo"], "texto")
	var empty := StyleBoxEmpty.new()
	result.set_type_variation("Vazio", "Button")
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		result.set_stylebox(state, "Vazio", empty)
	# Fields.
	result.set_stylebox("normal", "LineEdit", style("campo"))
	result.set_stylebox("read_only", "LineEdit", style("botao-inativo"))
	result.set_stylebox("focus", "LineEdit", style("campo-foco"))
	result.set_color("font_color", "LineEdit", text)
	result.set_color("font_uneditable_color", "LineEdit", Tokens.color("inativo-texto"))
	result.set_color("font_placeholder_color", "LineEdit", Tokens.color("inativo-texto"))
	result.set_color("caret_color", "LineEdit", Tokens.color("destaque"))
	result.set_color("selection_color", "LineEdit", Tokens.color("acao"))
	# Sliders.
	result.set_stylebox("slider", "HSlider", _thin("barra", 5))
	result.set_stylebox("grabber_area", "HSlider", _thin("barra-a", 5))
	result.set_stylebox("grabber_area_highlight", "HSlider", _thin("barra-a", 5))
	var knob := _round_icon("botao-circulo", 22)
	result.set_icon("grabber", "HSlider", knob)
	result.set_icon("grabber_highlight", "HSlider", knob)
	result.set_icon("grabber_disabled", "HSlider", knob)
	# Scroll.
	for bar in ["VScrollBar", "HScrollBar"]:
		result.set_stylebox("scroll", bar, _pill(Tokens.color("tinta"), 8))
		result.set_stylebox("grabber", bar, _pill(Tokens.color("acao"), 8))
		result.set_stylebox("grabber_highlight", bar, _pill(Tokens.color("time-a"), 8))
		result.set_stylebox("grabber_pressed", bar, _pill(Tokens.color("destaque"), 8))
	result.set_stylebox("background", "ProgressBar", style("barra"))
	result.set_stylebox("fill", "ProgressBar", style("barra-a"))
	# Lists, menus and tips.
	result.set_stylebox("panel", "PopupMenu", style("aviso"))
	result.set_stylebox("hover", "PopupMenu", style("seletor-foco"))
	result.set_color("font_color", "PopupMenu", text)
	result.set_color("font_hover_color", "PopupMenu", text)
	result.set_font_size("font_size", "PopupMenu", Tokens.size("corpo"))
	result.set_constant("v_separation", "PopupMenu", 14)
	result.set_stylebox("panel", "TooltipPanel", style("aviso"))
	result.set_color("font_color", "TooltipLabel", text)
	result.set_font_size("font_size", "TooltipLabel", Tokens.size("apoio"))
	for control in ["HBoxContainer", "VBoxContainer"]:
		result.set_constant("separation", control, Tokens.space(3))
	# Toggle: the switch is drawn, never the platform check mark.
	var row := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		result.set_stylebox(state, "CheckBox", row)
		result.set_stylebox(state, "CheckButton", row)
	result.set_stylebox("focus", "CheckButton", _ring(6))
	result.set_stylebox("focus", "CheckBox", _ring(6))
	for kind in ["CheckButton", "CheckBox"]:
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			result.set_color(state, kind, text)
		result.set_constant("h_separation", kind, 10)
	for name in ["checked", "checked_mirrored"]:
		result.set_icon(name, "CheckButton", _switch(true))
	for name in ["unchecked", "unchecked_mirrored"]:
		result.set_icon(name, "CheckButton", _switch(false))
	result.set_icon("checked", "CheckBox", _switch(true))
	result.set_icon("unchecked", "CheckBox", _switch(false))
	result.set_icon("arrow", "OptionButton", Icons.texture("seta-baixo", 18, text))
	return result

func _button_type(result: Theme, name: String, base: String, boxes: Array, color: String) -> void:
	if not base.is_empty():
		result.set_type_variation(name, base)
	for pair in [["normal", 0], ["hover", 1], ["pressed", 2], ["hover_pressed", 2], ["disabled", 3]]:
		result.set_stylebox(pair[0], name, style(boxes[pair[1]]))
	result.set_stylebox("focus", name, _ring(Tokens.radius("m")))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		result.set_color(state, name, Tokens.color(color))
	for state in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		result.set_color(state, name, Color.WHITE)
	result.set_color("icon_disabled_color", name, Color(1, 1, 1, 0.45))
	result.set_color("font_disabled_color", name, Tokens.color("inativo-texto"))
	result.set_font("font", name, bold)
	result.set_font_size("font_size", name, Tokens.size("corpo"))
	result.set_constant("h_separation", name, 8)

func _ring(radius: int) -> StyleBoxFlat:
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = Tokens.color("foco")
	ring.set_border_width_all(2)
	ring.set_corner_radius_all(radius)
	ring.set_expand_margin_all(2)
	return ring

func _pill(color: Color, width: int) -> StyleBoxFlat:
	var pill := StyleBoxFlat.new()
	pill.bg_color = color
	pill.set_corner_radius_all(width / 2)
	pill.set_content_margin_all(width * 0.5)
	return pill

func _thin(name: String, half: int) -> StyleBox:
	var thin: StyleBoxTexture = style(name).duplicate()
	thin.content_margin_top = half
	thin.content_margin_bottom = half
	return thin

func _round_icon(name: String, side: int) -> Texture2D:
	var image: Image = style(name).texture.get_image()
	image.resize(side * Boxes.DENSITY, side * Boxes.DENSITY, Image.INTERPOLATE_LANCZOS)
	var icon := ImageTexture.create_from_image(image)
	icon.set_size_override(Vector2i(side, side))
	return icon

func _switch(on: bool) -> Texture2D:
	const D := 3
	var size := Vector2i(46, 26)
	var image := Image.create(size.x * D, size.y * D, false, Image.FORMAT_RGBA8)
	var track := Tokens.color("sucesso") if on else Tokens.color("inativo")
	var ink := Tokens.color("tinta")
	var knob := Vector2(33.0 if on else 13.0, 13.0)
	for y in image.get_height():
		for x in image.get_width():
			var point := Vector2(x + 0.5, y + 0.5) / D
			var spine := Vector2(clampf(point.x, 13.0, 33.0), 13.0)
			var edge := point.distance_to(spine) - 12.5
			var alpha := clampf(0.5 - edge * D, 0.0, 1.0)
			if alpha <= 0.0:
				continue
			var color := ink.lerp(track, clampf(0.5 - (edge + 2.0) * D, 0.0, 1.0))
			var button := point.distance_to(knob) - 8.0
			color = color.lerp(ink, clampf(0.5 - (button - 1.5) * D, 0.0, 1.0))
			color = color.lerp(Tokens.color("texto"), clampf(0.5 - button * D, 0.0, 1.0))
			image.set_pixel(x, y, Color(color, alpha))
	var icon := ImageTexture.create_from_image(image)
	icon.set_size_override(size)
	return icon

# ------------------------------------------------------- shared `ui.gd` API

func box(color: Color, radius: int = 12, border: Color = Color.TRANSPARENT, width: int = 1) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = color
	result.set_corner_radius_all(radius)
	result.border_color = border
	result.set_border_width_all(width)
	result.content_margin_left = 14
	result.content_margin_right = 14
	result.content_margin_top = 5
	result.content_margin_bottom = 5
	return result

func metal_box(_color: Color = Color.WHITE, _edge: Color = Color.WHITE) -> StyleBox:
	return style("botao")

func panel(parent: Node, position: Vector2, size: Vector2, _color: Color = Color.WHITE, _radius: int = 14) -> Panel:
	var node := Panel.new()
	node.theme = theme
	node.position = position
	node.size = size
	node.add_theme_stylebox_override("panel", style("janela"))
	parent.add_child(node)
	return node

func label(parent: Node, text: String, position: Vector2, size: Vector2, font_size: int = 17, color: Color = Color.WHITE, strong: bool = false) -> Label:
	var node := Label.new()
	node.text = text
	node.position = position
	node.size = size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_font_override("font", bold if strong else font)
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	parent.add_child(node)
	return node

func button(parent: Node, text: String, position: Vector2, size: Vector2, callback: Callable, primary: bool = false) -> Button:
	var node := botao(text, callback, "Principal" if primary else "")
	node.position = position
	node.custom_minimum_size = Vector2.ZERO
	node.size = size
	parent.add_child(node)
	return node

func slider(parent: Node, position: Vector2, size: Vector2, minimum: float, maximum: float, value: float, callback: Callable) -> HSlider:
	var node := deslizante(minimum, maximum, value, callback)
	node.custom_minimum_size = Vector2.ZERO
	node.position = position
	node.size = size
	parent.add_child(node)
	return node

# -------------------------------------------------------------- components

## Button. `kind`: "" common, "Principal", "Perigo", "Seletor", "Cartao".
func botao(text: String, callback: Callable, kind: String = "", icon: String = "", tip: String = "") -> Button:
	var node := Button.new()
	node.theme = theme
	node.text = text
	node.theme_type_variation = kind
	node.focus_mode = Control.FOCUS_NONE
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.custom_minimum_size = Vector2(Tokens.touch(), Tokens.touch())
	if not icon.is_empty():
		node.icon = Icons.texture(icon, 22, Tokens.color("tinta" if kind == "Principal" else "texto"))
		node.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if text.is_empty() else HORIZONTAL_ALIGNMENT_LEFT
	node.tooltip_text = tip
	if callback.is_valid():
		node.pressed.connect(callback)
	node.button_down.connect(_press.bind(node, true))
	node.button_up.connect(_press.bind(node, false))
	return node

## 0.12 s scale answer. The command itself never waits for it.
func _press(node: Button, down: bool) -> void:
	if not node.is_inside_tree():
		return
	node.pivot_offset = node.size * 0.5
	var tween := node.create_tween()
	tween.tween_property(node, "scale", Vector2(0.97, 0.97) if down else Vector2.ONE, Tokens.motion("button"))

## `kind`: "", "Interno", "Poco", "PocoP", "Janela", "Aviso", "FaixaA", "FaixaB".
func painel(kind: String = "") -> PanelContainer:
	var node := PanelContainer.new()
	node.theme = theme
	node.theme_type_variation = kind
	return node

func texto(text: String, size: String = "corpo", color: String = "texto", strong: bool = false) -> Label:
	var node := Label.new()
	node.theme = theme
	node.text = text
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_font_size_override("font_size", Tokens.size(size))
	node.add_theme_color_override("font_color", Tokens.color(color))
	if size in ["titulo", "secao"]:
		node.add_theme_font_override("font", display)
	elif strong:
		node.add_theme_font_override("font", bold)
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return node

## Label that keeps its box: long names get an ellipsis and the full text as tip.
func texto_curto(text: String, size: String = "corpo", color: String = "texto", strong: bool = false) -> Label:
	var node := texto(text, size, color, strong)
	node.clip_text = true
	node.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return node

## Segmented choice. Each option answers with its index.
func seletor(options: Array, chosen: int, callback: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.theme = theme
	row.add_theme_constant_override("separation", Tokens.space(1))
	var group := ButtonGroup.new()
	for index in options.size():
		var node := botao(str(options[index]), callback.bind(index), "Seletor")
		node.toggle_mode = true
		node.button_group = group
		node.focus_mode = Control.FOCUS_ALL
		node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		node.set_pressed_no_signal(index == chosen)
		row.add_child(node)
	return row

func deslizante(minimum: float, maximum: float, value: float, callback: Callable) -> HSlider:
	var node := HSlider.new()
	node.theme = theme
	node.min_value = minimum
	node.max_value = maximum
	node.step = 1.0
	node.value = value
	node.focus_mode = Control.FOCUS_ALL
	node.custom_minimum_size = Vector2(120, Tokens.touch())
	node.value_changed.connect(callback)
	return node

func interruptor(text: String, on: bool, callback: Callable) -> CheckButton:
	var node := CheckButton.new()
	node.theme = theme
	node.text = text
	node.custom_minimum_size.y = Tokens.touch()
	node.set_pressed_no_signal(on)
	node.toggled.connect(callback)
	return node

func campo(text: String, placeholder: String) -> LineEdit:
	var node := LineEdit.new()
	node.theme = theme
	node.text = text
	node.placeholder_text = placeholder
	node.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	node.custom_minimum_size.y = Tokens.touch()
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return node

func lista(options: Array, chosen: int, callback: Callable) -> OptionButton:
	var node := OptionButton.new()
	node.theme = theme
	node.custom_minimum_size.y = Tokens.touch()
	for option in options:
		node.add_item(str(option))
	node.get_popup().theme = theme
	node.select(chosen)
	node.item_selected.connect(callback)
	return node

func cartao(callback: Callable, minimum: Vector2, tip: String = "") -> Button:
	var node := botao("", callback, "Cartao", "", tip)
	node.custom_minimum_size = minimum.max(Vector2(Tokens.touch(), Tokens.touch()))
	node.toggle_mode = false
	return node

func etiqueta(text: String, highlight: bool = false) -> PanelContainer:
	var node := painel("EtiquetaDestaque" if highlight else "Etiqueta")
	node.add_child(texto(text, "nota", "tinta" if highlight else "texto", true))
	node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return node

## `kind`: "a", "b", "sucesso", "perigo".
func barra(value: float, maximum: float, kind: String = "a") -> ProgressBar:
	var node := ProgressBar.new()
	node.theme = theme
	node.show_percentage = false
	node.max_value = maximum
	node.value = value
	node.custom_minimum_size = Vector2(60, 14)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_stylebox_override("fill", style("barra-" + kind))
	return node

## Centred window over a veil. Returns {"layer", "panel", "body"}.
func janela(parent: Control, size: Vector2, title: String, close: Callable = Callable()) -> Dictionary:
	var layer := Control.new()
	layer.theme = theme
	layer.size = parent.size
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(layer)
	var veil := ColorRect.new()
	veil.color = Tokens.color("veu")
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(veil)
	var node := painel("Janela")
	node.custom_minimum_size = size
	layer.add_child(node)
	node.size = size
	node.position = ((layer.size - size) * 0.5).round()
	var body := VBoxContainer.new()
	node.add_child(body)
	if not title.is_empty():
		var head := HBoxContainer.new()
		var name := texto(title, "titulo")
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(name)
		if close.is_valid():
			head.add_child(botao("", close, "", "fechar", I18n.text("Fechar")))
		body.add_child(head)
	abrir(node)
	return {"layer": layer, "panel": node, "body": body}

## 0.2 s entrance; input is live from the first frame.
func abrir(node: Control) -> void:
	if not node.is_inside_tree():
		return
	node.pivot_offset = node.size * 0.5
	node.scale = Vector2(0.96, 0.96)
	node.modulate.a = 0.0
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "scale", Vector2.ONE, Tokens.motion("window")).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "modulate:a", 1.0, Tokens.motion("window"))

func aviso(text: String) -> PanelContainer:
	var node := painel("Aviso")
	node.add_child(texto(text, "corpo"))
	return node

## Team strip with the diagonal stripes of the identity. `team`: "A" or "B".
## Dica fora da barra: acima do botão (ou abaixo, no alto da tela), para não
## cobrir o ângulo e a força como a dica padrão, que segue o mouse.
func dica(node: Control, text: String, left: float = 8.0) -> void:
	var note := aviso(text)
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.z_index = 5
	note.hide()
	node.get_parent().add_child(note)
	node.set_meta("dica", note)
	node.mouse_exited.connect(note.hide)
	node.mouse_entered.connect(func():
		var space := note.get_combined_minimum_size()
		note.size = space
		var middle := node.position.x + (node.size.x * node.scale.x - space.x) * 0.5
		var above := node.position.y - space.y - 18.0
		note.position = Vector2(clampf(middle, left, 1272.0 - space.x), above if above > 8.0 else node.position.y + node.size.y * node.scale.y + 18.0)
		note.show())

func faixa(team: String, text: String) -> PanelContainer:
	var node := painel("Faixa" + team)
	var stripes := Control.new()
	stripes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stripes.clip_contents = true
	stripes.draw.connect(func(): listras(stripes, Rect2(Vector2(stripes.size.x - 96.0, -4), Vector2(96, stripes.size.y + 8)), Tokens.color("tinta", 0.16)))
	node.add_child(stripes)
	node.add_child(texto(text, "corpo", "tinta", true))
	return node

static func listras(view: CanvasItem, area: Rect2, color: Color, shift: float = 0.0) -> void:
	var step := 18.0
	var x := area.position.x - area.size.y + fposmod(shift, step)
	while x < area.end.x:
		view.draw_colored_polygon(PackedVector2Array([Vector2(x + area.size.y, area.position.y), Vector2(x + area.size.y + step * 0.5, area.position.y), Vector2(x + step * 0.5, area.end.y), Vector2(x, area.end.y)]), color)
		x += step

func imagem(texture: Texture2D, minimum: Vector2, cover: bool = false) -> TextureRect:
	var node := TextureRect.new()
	node.texture = texture
	node.custom_minimum_size = minimum
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node

static func espaco(horizontal: bool = true) -> Control:
	var node := Control.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if horizontal:
		node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		node.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return node

static func margens(node: Control, step: int = 3) -> MarginContainer:
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, Tokens.space(step))
	margin.add_child(node)
	return margin
