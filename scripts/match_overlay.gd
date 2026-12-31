extends RefCounted
## Help, native battle options, item selection and result layers. Owns the
## open layer and its popups; the scene reacts to `opened`/`closed` (pause,
## charge, Options button) and the builders below only read the scene.

const Match = preload("res://scripts/match.gd")
const ResultWindow = preload("res://scripts/classic_result.gd")
const Scenery = preload("res://scripts/design/scenery.gd")

const HELP := [
	["← / → ou A / D", "Mover o veículo"],
	["↑ / ↓ ou W / S", "Ângulo, 1° por toque"],
	["ESPAÇO", "Segurar carrega a barra; soltar dispara"],
	["Modo Drag (ESC)", "Arrastar → no mapa: força; soltar dispara"],
	["TAB ou 1 / 2 / 3", "Trocar o tiro (S1, S2, SS)"],
	["F8 / F", "Passar o turno / virar parado"],
	["ESC / P", "Menu clássico (OK confirma, X cancela)"],
	["F1–F6 ou clique", "Item da barra (um por turno; trava o SS)"],
	["Arrastar a tela", "Olhar o mapa (botão direito no Drag)"],
	["F11", "Tela cheia ou janela"],
]

signal opened(kind: String)
signal closed

var root: Control
var options
var kind := ""
var layer: Control = null
var message_card: Panel = null
var options_popup: Control = null
var items_popup: Control = null
var settings_popup: Control = null
var settings_draft := {}

## A new screen root: nothing is open on it.
func attach(new_root: Control, saved_options) -> void:
	root = new_root
	options = saved_options
	layer = null
	kind = ""
	options_popup = null
	settings_popup = null

func is_open() -> bool:
	return layer != null

## Full-screen layer that pauses the match and blocks the HUD below it.
func open(kind_name: String) -> Control:
	if kind == "options" and options_popup != null:
		options_popup.restore()
	if kind == "settings" and settings_popup != null:
		settings_popup.restore()
	if is_instance_valid(layer):
		root.remove_child(layer)
		layer.queue_free()
	kind = kind_name
	layer = Control.new()
	layer.size = Vector2(1280, 800)
	root.add_child(layer)
	options_popup = null
	settings_popup = null
	opened.emit(kind_name)
	return layer

func make(host, kind_name: String) -> Panel:
	open(kind_name)
	var shade := ColorRect.new()
	Scenery.veil(shade, host.fills_window())
	shade.color = Color(0.025, 0.09, 0.12, 0.73)
	layer.add_child(shade)
	return host.ui.panel(layer, Vector2(360, 155), Vector2(560, 490), host.ui.INK, 22)

func close() -> void:
	if kind == "options" and options_popup != null:
		options_popup.restore()
	if kind == "settings" and settings_popup != null:
		settings_popup.restore()
	if is_instance_valid(layer):
		root.remove_child(layer)
		layer.queue_free()
	layer = null
	kind = ""
	options_popup = null
	settings_popup = null
	closed.emit()

func show_help(host) -> void:
	var card := make(host, "help")
	host.ui.label(card, "Como jogar", Vector2(32, 25), Vector2(490, 50), 32, host.ui.CREAM, true)
	# Two columns: the key names never push the explanations out of line.
	for index in range(HELP.size()):
		if index == HELP.size() - 1 and host.android_enabled():
			continue
		host.ui.label(card, HELP[index][0], Vector2(32, 80 + index * 26), Vector2(150, 26), 16, host.ui.AMBER)
		host.ui.label(card, HELP[index][1], Vector2(190, 80 + index * 26), Vector2(346, 26), 16)
	host.ui.label(card, "Vento 2D e clima mudam a cada rodada (ícones no topo). Colunas\nalteram o tiro: Força, Fraqueza, Espelho, Tornado, Elétrico; Thor\natinge o impacto. Zere a vida ou derrube o adversário para vencer.", Vector2(32, 344), Vector2(500, 70), 14, host.ui.MUTED)
	host.ui.button(card, "ENTENDI", Vector2(32, 424), Vector2(496, 42), host.close_overlay, true)

func show_options(host) -> void:
	if host.screen != "match" or host.model.phase == Match.PHASE_FINISHED:
		return
	if kind == "options":
		return
	open("options")
	options_popup = host.OptionsPopup.new(options)
	options_popup.changed.connect(host.apply_options)
	options_popup.accepted.connect(host.accept_options)
	options_popup.cancelled.connect(host.cancel_options)
	options_popup.quit_requested.connect(show_quit.bind(host))
	layer.add_child(options_popup)

## Menu: PopupSelectItem over a shade; Accept or ESC saves the loadout.
func show_items(host) -> void:
	if host.screen != "menu":
		return
	open("items")
	var shade := ColorRect.new()
	Scenery.veil(shade, host.fills_window())
	shade.color = Color(0.025, 0.09, 0.12, 0.55)
	layer.add_child(shade)
	items_popup = host.SelectItemPopup.new(options, host.item_art)
	items_popup.accepted.connect(host.accept_items)
	layer.add_child(items_popup)

## Desktop focus loss (ADR-179): the turn clock waits for the player.
func show_focus_pause(host) -> void:
	message(host, "pause", "Jogo em pausa", "O relógio parou quando você saiu da janela.")
	host.ui.button(message_card, "CONTINUAR", Vector2(32, 148), Vector2(456, 46), host.close_overlay, true)

## QUIT ends the match for good, so it asks first. The preview of the options
## window behind it is dropped, as with X.
func show_quit(host) -> void:
	host.close_overlay()
	message(host, "quit", "Sair da partida?", "Seu mobile sai da partida, sem XP nem gold." if host.lan.battle != null else "A partida acaba agora, sem XP nem gold.")
	host.ui.button(message_card, "CONTINUAR JOGANDO", Vector2(32, 148), Vector2(220, 46), host.close_overlay, true)
	host.ui.button(message_card, "SAIR DA PARTIDA", Vector2(268, 148), Vector2(220, 46), host.quit_battle_options)

func message(host, kind_name: String, title: String, body: String) -> void:
	message_card = make(host, kind_name)
	message_card.position = Vector2(380, 285)
	message_card.size = Vector2(520, 226)
	host.ui.label(message_card, title, Vector2(32, 26), Vector2(456, 44), 28, host.ui.CREAM, true)
	host.ui.label(message_card, body, Vector2(32, 84), Vector2(456, 30), 17, host.ui.MUTED)

func show_pause(host) -> void:
	# Compatibility for callers/captures; there is only one battle menu.
	show_options(host)

## Original result window (REQ-50/ADR-139): drawn straight over the battle,
## no shade; the transparent layer blocks the HUD, as the client removes its
## buttons. OK returns to the room (adaptation: the 0x3f8 handler is unproven).
func show_result(host) -> void:
	if host.screen != "match" or host.model.phase != Match.PHASE_FINISHED:
		return
	if host.lan.battle != null and not host.lan.battle.finished():
		return
	open("result")
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var network: bool = host.lan.battle != null
	var teams: Array = ResultWindow.network_teams(host.model, host.lan.names(), host.lan.ranks()) if network \
		else ResultWindow.training_teams(host.model, host.profile, host.reward, host.gold_reward)
	var window = ResultWindow.new(teams, ResultWindow.winner_team(host.model), host.lan.leave_result if network else host.show_menu)
	window.scale = Vector2(1.6, 1.6)
	if not host.profile.last_save_ok:
		window.notice = "Não foi possível salvar o progresso."
	layer.add_child(window)
	if network:
		return
	# Extra of the port (ADR-179), beside the native OK.
	var again: Button = host.ui.button(layer, "JOGAR DE NOVO", Vector2(820, 709), Vector2(230, 62), host.rematch, true)
	again.name = "ResultRematch"
	again.tooltip_text = "Mesmos pilotos e mapa, com nova sorte"

## Global preferences are accessible before Create, over the lobby.
func show_settings(host) -> void:
	if host.screen!="lobby" or kind=="settings":
		return
	open("settings")
	var shade := ColorRect.new()
	Scenery.veil(shade, host.fills_window())
	shade.color = Color(0.02,0.05,0.1,0.62)
	layer.add_child(shade)
	settings_draft = {"difficulty":host.cpu_difficulty,"weather":host.weather_mode}
	settings_popup = preload("res://scripts/settings_panel.gd").new(host.ui,options,host.profile.nickname,
		func(): accept_settings(host), close,
		func(index: int): settings_draft.difficulty=index,
		func(mode: String): settings_draft.weather=mode)
	settings_popup.nickname_input.editable = host.account_id.is_empty()
	settings_popup.changed.connect(host.apply_options)
	settings_popup.cancelled.connect(close)
	layer.add_child(settings_popup)
	settings_popup.begin_edit()
	for index in settings_popup.difficulty_buttons.size():
		settings_popup.difficulty_buttons[index].set_pressed_no_signal(index==host.cpu_difficulty)
	for index in settings_popup.weather_buttons.size():
		settings_popup.weather_buttons[index].set_pressed_no_signal(index==(1 if host.weather_mode=="all" else 0))
	settings_popup.visible = true
	if host.android_enabled():
		# Settings also contains audio/options: open IME only on a deliberate tap.
		settings_popup.nickname_input.select_all_on_focus=true
	else:
		settings_popup.nickname_input.grab_focus()

func accept_settings(host) -> void:
	if kind!="settings" or settings_popup==null:
		return
	if not host.save_front_settings(settings_popup.nickname_input.text):
		settings_popup.show_save_error()
		return
	host.cpu_difficulty = settings_draft.difficulty
	host.set_weather(settings_draft.weather)
	host.remember_room()
	settings_popup.commit()
	close()
