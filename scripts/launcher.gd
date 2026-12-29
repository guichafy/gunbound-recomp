extends Control
## Desktop entry point. Only the authenticated profile crosses into main.tscn.
const Accounts = preload("res://scripts/local_accounts.gd")
const Profile = preload("res://scripts/profile.gd")
const Store = preload("res://scripts/json_store.gd")
const Options = preload("res://scripts/options.gd")
const WindowMode = preload("res://scripts/window_mode.gd")
const I18n = preload("res://scripts/i18n.gd")
const GameScene = preload("res://scenes/main.tscn")
const SIZE := Vector2i(560, 648)
const INK := Color("203452")
const BLUE := Color("506fa4")
const GREEN := Color("35813b")
enum Page { LOGIN, CREATE, OPTIONS }

var accounts := Accounts.new()
var ui := preload("res://scripts/ui.gd").new()
var page := Page.LOGIN
var worker := Thread.new()
var poster: TextureRect
var form: Control
var username: LineEdit
var password: LineEdit
var confirmation: LineEdit
var preferences: Control
var language: OptionButton
var remember: CheckBox
var feedback: Label
var back: Button
var options: Button
var start: Button
var remember_id := false
var remembered_id := ""
var locale := "en"

static func window_rect(area: Rect2i) -> Rect2i:
	# Leave room for native window decorations, including on small laptop screens.
	var scale_factor := minf(area.size.x * 0.90 / SIZE.x, area.size.y * 0.84 / SIZE.y)
	var extent := Vector2i((Vector2(SIZE) * scale_factor).round())
	return Rect2i(area.position + (area.size - extent) / 2, extent)

func fit_window() -> void:
	var window := get_window()
	var area := DisplayServer.screen_get_usable_rect(window.current_screen)
	if area.has_area():
		var rect := window_rect(area)
		window.size = rect.size
		window.position = rect.position

func _ready() -> void:
	set_process(false)
	if OS.has_feature("android") or OS.get_cmdline_user_args().has("--ci-smoke"):
		get_tree().change_scene_to_packed.call_deferred(GameScene)
		return
	var window := get_window()
	window.title = "Gunbound Recomp"
	window.content_scale_size = SIZE
	if DisplayServer.get_name() != "headless":
		window.mode = Window.MODE_WINDOWED
		window.unresizable = true
		fit_window()
		window.dpi_changed.connect(fit_window)
	size = SIZE
	var saved = Store.read_dict(_settings_path())
	if saved != null:
		locale = I18n.normalize(saved.get("language"))
		remember_id = saved.get("remember") == true
		if remember_id and saved.get("id") is String and Accounts.valid_id(saved.id):
			remembered_id = saved.id
	I18n.set_locale(locale)
	_build()
	username.text = remembered_id
	_show_page(Page.LOGIN)

func _settings_path() -> String:
	return accounts.base.path_join("launcher.json")

func _build() -> void:
	var frame := Panel.new()
	frame.size = SIZE
	add_child(frame)
	frame.add_theme_stylebox_override("panel", ui.box(Color("cbd7e9"), 0, Color("eef6ff"), 2))
	poster = TextureRect.new()
	poster.texture = preload("res://assets/launcher/poster.png")
	poster.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	poster.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	poster.position = Vector2(10, 10)
	add_child(poster)
	form = Control.new()
	form.position = Vector2(0, 454)
	add_child(form)
	username = _field("Seu ID", 0)
	password = _field("Senha", 1)
	confirmation = _field("Confirmar", 2)
	username.text_submitted.connect(func(_value): password.grab_focus())
	password.text_submitted.connect(func(_value):
		if page == Page.CREATE:
			confirmation.grab_focus()
		else:
			_submit())
	confirmation.text_submitted.connect(func(_value): _submit())
	preferences = Control.new()
	preferences.position = form.position
	add_child(preferences)
	_caption(preferences, "Idioma do iniciador", Vector2(14, 0), 207)
	language = OptionButton.new()
	language.add_item("English")
	language.add_item("Português (Brasil)")
	language.position = Vector2(232, 0)
	language.size = Vector2(246, 38)
	preferences.add_child(language)
	language.item_selected.connect(func(index): I18n.set_locale(I18n.LOCALES[index]))
	remember = CheckBox.new()
	remember.position = Vector2(222, 46)
	remember.text = "Lembrar meu ID"
	remember.add_theme_color_override("font_color", INK)
	remember.add_theme_color_override("font_hover_color", INK)
	remember.add_theme_color_override("font_pressed_color", INK)
	preferences.add_child(remember)
	feedback = ui.label(self, "", Vector2(8, 546), Vector2(544, 32), 16, INK)
	feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	back = _button(14, 134, BLUE, _secondary)
	options = _button(158, 122, BLUE, _show_page.bind(Page.OPTIONS))
	options.text = "Opções"
	start = _button(344, 202, GREEN, _submit)

func _caption(parent: Control, title: String, at: Vector2, width: int) -> Label:
	var label := ui.label(parent, title, at, Vector2(width, 38), 18, INK, true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label

func _field(title: String, row: int) -> LineEdit:
	var label := _caption(form, title, Vector2(8, row * 45), 144)
	var field := LineEdit.new()
	field.position = Vector2(164, row * 45)
	field.size = Vector2(308, 38)
	field.secret = row > 0
	field.accessibility_name = I18n.text(title)
	field.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	field.add_theme_font_override("font", ui.font)
	field.add_theme_font_size_override("font_size", 19)
	field.add_theme_color_override("font_color", INK)
	field.add_theme_color_override("caret_color", INK)
	field.add_theme_color_override("font_uneditable_color", INK)
	field.add_theme_stylebox_override("normal", ui.box(Color.WHITE, 3, Color("8499b6"), 2))
	field.add_theme_stylebox_override("focus", ui.box(Color.TRANSPARENT, 3, Color("2278dc"), 2))
	form.add_child(field)
	field.visibility_changed.connect(func(): label.visible = field.visible)
	return field

func _button(x: int, width: int, color: Color, action: Callable) -> Button:
	var button := ui.button(self, "", Vector2(x, 588), Vector2(width, 46), action)
	button.focus_mode = FOCUS_ALL
	button.add_theme_font_size_override("font_size", 21)
	button.add_theme_color_override("font_shadow_color", INK)
	button.add_theme_constant_override("shadow_offset_y", 2)
	button.add_theme_constant_override("shadow_offset_x", 1)
	for state in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var tint := color
		if state == "hover":
			tint = tint.lightened(0.12)
		elif state == "pressed" or state == "hover_pressed":
			tint = tint.darkened(0.22)
		elif state == "disabled":
			tint = Color("9eacc2")
		button.add_theme_stylebox_override(state, _bevel(tint))
	button.add_theme_stylebox_override("focus", ui.box(Color.TRANSPARENT, 9, Color("ffcb45"), 2))
	return button

## Small nine-patch with the rounded metal lip and gloss of the desktop launcher.
func _bevel(tint: Color) -> StyleBoxTexture:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0, 0.10, 0.46, 0.49, 0.85, 1])
	gradient.colors = PackedColorArray([INK, tint.lightened(0.58), tint.lightened(0.09),
		tint.darkened(0.08), tint.darkened(0.24), tint.lightened(0.18)])
	var patch := Image.create(24, 46, false, Image.FORMAT_RGBA8)
	for y in 46:
		var color := gradient.sample(y / 45.0)
		for x in 24:
			var corner := Vector2(clampi(x, 9, 14), clampi(y, 9, 36))
			var distance := Vector2(x, y).distance_to(corner)
			var pixel := INK if distance >= 7.5 else color
			pixel.a = clampf(9.5 - distance, 0.0, 1.0)
			patch.set_pixel(x, y, pixel)
	var style := StyleBoxTexture.new()
	style.texture = ImageTexture.create_from_image(patch)
	style.set_texture_margin_all(10)
	style.set_content_margin_all(3)
	return style

func _show_page(next: Page) -> void:
	page = next
	password.clear()
	confirmation.clear()
	form.visible = page != Page.OPTIONS
	preferences.visible = page == Page.OPTIONS
	confirmation.visible = page == Page.CREATE
	form.position.y = 410 if page == Page.CREATE else 454
	poster.size = Vector2(540, form.position.y - 22)
	back.text = "Novo ID" if page == Page.LOGIN else "Cancelar"
	options.visible = page == Page.LOGIN
	match page:
		Page.LOGIN:
			start.text = "Iniciar jogo"
			_message("Primeiro acesso? Crie um ID neste computador." if username.text.is_empty() else "")
			if username.text.is_empty():
				username.grab_focus()
			else:
				password.grab_focus()
		Page.CREATE:
			start.text = "Criar ID"
			_message("Crie uma senha local com pelo menos 8 caracteres.")
			username.grab_focus()
			username.select_all()
		Page.OPTIONS:
			start.text = "Salvar"
			remember.button_pressed = remember_id
			language.select(I18n.LOCALES.find(locale))
			language.grab_focus()
			_message("")

func _secondary() -> void:
	if page == Page.OPTIONS:
		I18n.set_locale(locale)
	_show_page(Page.CREATE if page == Page.LOGIN else Page.LOGIN)

func _message(text: String, error := false) -> void:
	feedback.text = text
	feedback.add_theme_color_override("font_color", Color("982230") if error else INK)

func _save_preferences(id: String) -> bool:
	var save_id := remember.button_pressed if page == Page.OPTIONS else remember_id
	var selected: String = I18n.LOCALES[language.selected] if page == Page.OPTIONS else locale
	var data := {"language": selected, "remember": save_id, "id": id if save_id else ""}
	if not Store.write_atomic(_settings_path(), data):
		_message("Não foi possível salvar as opções.", true)
		return false
	locale = data.language
	remember_id = save_id
	remembered_id = data.id
	return true

func _submit() -> void:
	if worker.is_started():
		return
	if page == Page.OPTIONS:
		if _save_preferences(username.text if Accounts.valid_id(username.text) else ""):
			_show_page(Page.LOGIN)
		return
	if page == Page.CREATE and confirmation.text != password.text:
		_message("As senhas não coincidem.", true)
		confirmation.grab_focus()
		confirmation.select_all()
		return
	var task := accounts.submit.bind(username.text.strip_edges(), password.text, page == Page.CREATE)
	if worker.start(task) != OK:
		_message(Accounts.STORAGE, true)
		return
	_busy(true)
	_message("Criando ID…" if page == Page.CREATE else "Verificando…")

func _busy(active: bool) -> void:
	set_process(active)
	for button in [back, options, start]:
		button.disabled = active
	for field in [username, password, confirmation]:
		field.editable = not active

func _process(_delta: float) -> void:
	if worker.is_alive():
		return
	var result = worker.wait_to_finish()
	_busy(false)
	password.clear()
	confirmation.clear()
	if result == null or result.has("error"):
		var problem: String = Accounts.STORAGE if result == null else result.error
		_message(problem, true)
		if problem in [Accounts.DUPLICATE, Accounts.ID_HINT]:
			username.grab_focus()
			username.select_all()
		else:
			password.grab_focus()
		return
	username.text = result.id
	if page == Page.CREATE:
		_show_page(Page.LOGIN)
		_message("ID criado. Digite a senha para entrar.")
		return
	if remember_id and remembered_id != result.id:
		_save_preferences(result.id)
	_enter_game(result)

func _enter_game(result: Dictionary) -> void:
	var game = GameScene.instantiate()
	game.account_id = result.id
	game.profile = Profile.new(result.path)
	game.options = Options.new(result.path.get_basename() + "-options.json")
	game.options.load_options()
	var window := get_window()
	window.content_scale_size = Vector2i(1280, 800)
	window.unresizable = false
	WindowMode.apply(window, game.options.fullscreen)
	get_tree().change_scene_to_node(game)

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and page != Page.LOGIN and not worker.is_started():
		_secondary()
		get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	if worker.is_started():
		worker.wait_to_finish()
