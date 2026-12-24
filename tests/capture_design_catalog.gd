extends SceneTree
## Development catalogue of the design system: every component and state.
## Godot --path . --script tests/capture_design_catalog.gd -- <output.png>
const Kit = preload("res://scripts/design/kit.gd")
const Icons = preload("res://scripts/design/icons.gd")
const Tokens = preload("res://scripts/design/tokens.gd")

func _init() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = Vector2i(1280, 720)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	RenderingServer.set_default_clear_color(Tokens.color("poco"))
	var kit = Kit.shared()
	var page := Control.new()
	page.theme = kit.theme
	page.size = Vector2(1280, 720)
	root.add_child(page)
	var columns := HBoxContainer.new()
	columns.position = Vector2(24, 20)
	columns.size = Vector2(1232, 680)
	page.add_child(columns)
	var left := section(kit, columns, "Botões")
	for kind in [["", "Comum"], ["Principal", "Principal"], ["Perigo", "Perigo"], ["Seletor", "Seletor"]]:
		var row := HBoxContainer.new()
		left.add_child(row)
		for state in ["normal", "hover", "pressed", "disabled"]:
			var node: Button = kit.botao(kind[1], Callable(), kind[0])
			node.custom_minimum_size.x = 84
			for other in ["normal", "disabled"]:
				node.add_theme_stylebox_override(other, node.get_theme_stylebox(state, kind[0] if kind[0] != "" else "Button"))
			if state == "pressed":
				node.add_theme_color_override("font_color", node.get_theme_color("font_pressed_color", kind[0] if kind[0] != "" else "Button"))
			node.disabled = state == "disabled"
			row.add_child(node)
	left.add_child(kit.seletor(["Leve", "Normal", "Precisa"], 1, func(_i): pass))
	left.add_child(kit.deslizante(0, 100, 62, func(_v): pass))
	left.add_child(kit.interruptor("Ligado", true, func(_v): pass))
	left.add_child(kit.interruptor("Desligado", false, func(_v): pass))
	left.add_child(kit.campo("Piloto", ""))
	left.add_child(kit.lista(["English", "Português (Brasil)"], 1, func(_i): pass))
	var middle := section(kit, columns, "Superfícies")
	middle.add_child(kit.faixa("A", "TIME A"))
	middle.add_child(kit.faixa("B", "TIME B"))
	for kind in ["a", "b", "sucesso", "perigo"]:
		middle.add_child(kit.barra(64, 100, kind))
	var tags := HBoxContainer.new()
	tags.add_child(kit.etiqueta("Etiqueta"))
	tags.add_child(kit.etiqueta("Destaque", true))
	middle.add_child(tags)
	middle.add_child(kit.aviso("Aviso curto com a próxima ação."))
	var cards := HBoxContainer.new()
	for state in ["normal", "hover", "pressed", "disabled"]:
		var card: Button = kit.cartao(Callable(), Vector2(70, 60))
		card.add_theme_stylebox_override("normal", card.get_theme_stylebox(state, "Cartao"))
		cards.add_child(card)
	middle.add_child(cards)
	for kind in ["Interno", "Poco", "Janela"]:
		var box: PanelContainer = kit.painel(kind)
		box.add_child(kit.texto(kind))
		middle.add_child(box)
	var right := section(kit, columns, "Texto, cores e ícones")
	for size in ["titulo", "secao", "corpo", "apoio", "nota"]:
		right.add_child(kit.texto("%s %d · ação, coração" % [size.capitalize(), Tokens.size(size)], size))
	var colors := HFlowContainer.new()
	colors.custom_minimum_size.x = 340
	for name in Tokens.data.colors:
		var chip := ColorRect.new()
		chip.color = Tokens.color(name)
		chip.custom_minimum_size = Vector2(38, 30)
		colors.add_child(chip)
	right.add_child(colors)
	var icons := HFlowContainer.new()
	icons.custom_minimum_size.x = 340
	for name in Icons.PATHS:
		icons.add_child(kit.imagem(Icons.texture(name, 30, Tokens.color("texto")), Vector2(38, 38)))
	right.add_child(icons)
	for index in 8:
		await process_frame
	root.get_texture().get_image().save_png(args[0] if args.size() > 0 else "user://design-catalog.png")
	quit()

func section(kit, parent: Control, title: String) -> VBoxContainer:
	var box: PanelContainer = kit.painel()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(box)
	var body := VBoxContainer.new()
	box.add_child(body)
	body.add_child(kit.texto(title, "secao"))
	return body
