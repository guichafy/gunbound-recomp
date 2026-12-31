extends "res://tests/support/suite.gd"
## ADR-179: pause on focus loss, exit confirmation, remembered room, distinct
## CPU levels, XP per level, rematch, enhanced HUD, window mode and shake.

const Match = preload("res://scripts/match.gd")
const CpuTactics = preload("res://scripts/cpu_tactics.gd")
const Options = preload("res://scripts/options.gd")
const Profile = preload("res://scripts/profile.gd")
const WindowMode = preload("res://scripts/window_mode.gd")
const JsonStore = preload("res://scripts/json_store.gd")
const I18n = preload("res://scripts/i18n.gd")
const Items = preload("res://scripts/items.gd")
const DIR := "res://.tools/comfort"
const PROFILE := DIR + "/test-profile.json"
const SAVED := DIR + "/test-profile-options.json"

## Sounds still held by the audio thread when each game closed.
var playbacks: Array[WeakRef] = []

func key(scene, code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	scene._unhandled_key_input(event)

func button(node: Node, text: String) -> BaseButton:
	for child in node.find_children("*", "Button", true, false):
		if child.text == text:
			return child
	return null

func open_game() -> Node:
	var scene = load("res://scenes/main.tscn").instantiate()
	scene.profile = Profile.new(PROFILE)
	# Muting after _ready hides the lobby playback before close_game can track it.
	scene.sound = load("res://scripts/sound.gd").new()
	scene.sound.muted = true
	root.add_child(scene)
	scene.set_process(false)
	scene.opening = 0
	return scene

func close_game(scene) -> void:
	playbacks.append_array(audio_playbacks(scene.sound))
	root.remove_child(scene)
	scene.free()

func finish_with(scene, loser: int) -> void:
	scene.model.actors[loser].hp = 0
	scene.model.check_end()
	scene.consume_events()
	scene.show_result()

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	for path in [PROFILE, SAVED]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var locale := TranslationServer.get_locale()
	TranslationServer.set_locale("pt_BR")
	check_options()
	check_scene()
	check_restore()
	check_cpu()
	check_text()
	TranslationServer.set_locale(locale)
	await await_audio_release(playbacks)
	finish("COMFORT CHECKS")

func check_options() -> void:
	var options = Options.new(SAVED)
	check(options.hud_plus and options.screen_shake and options.fullscreen and options.room.is_empty(), "Defaults: enhanced HUD, shake and full screen on; no room yet")
	options.hud_plus = false
	options.sfx = 33
	check(options.save_options(), "Options are saved")
	options.sfx = 90
	check(options.save_value("room", {"map": "random"}), "One value is saved alone")
	var again = Options.new(SAVED)
	again.load_options()
	check(not again.hud_plus and again.room == {"map": "random"}, "Both writes come back")
	check(again.sfx == 33, "A preview that was not accepted does not leak into the file")
	JsonStore.write_atomic(SAVED, {"version": 1, "hud_plus": "yes", "fullscreen": 3, "room": []})
	again = Options.new(SAVED)
	again.load_options()
	check(again.hud_plus and again.fullscreen and again.room.is_empty(), "Damaged values keep the defaults")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVED))
	var profile = Profile.new(DIR + "/xp.json")
	for sample in [[0, 90], [1, 120], [2, 160]]:
		check(profile.award("win-%d" % sample[0], true, false, 0, sample[0]) == sample[1], "Victory on level %d gives %d XP" % sample)
	check(profile.award("draw", false, true, 0, 2) == 70 and profile.award("loss", false, false, 0, 2) == 45, "Draw and defeat do not depend on the level")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR + "/xp.json"))
	var rect := WindowMode.window_rect(Rect2i(0, 40, 1920, 1040))
	check(absf(float(rect.size.x) / rect.size.y - 1.6) < 0.01 and Rect2i(0, 40, 1920, 1040).encloses(rect), "The window is 16:10 and fits the usable screen")

func check_scene() -> void:
	var scene = open_game()
	scene.set_focused(false)
	check(not scene.overlays.is_open(), "Losing focus in the room opens nothing")
	scene.set_focused(true)
	scene.start_match()
	var clock: float = scene.model.turn_time
	scene.aim.charging = true
	scene.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(scene.overlays.kind == "pause" and scene.paused and not scene.aim.charging, "Losing focus pauses the battle and drops the charge")
	for frame in 10:
		scene._process(0.1)
	check(scene.model.turn_time == clock, "The turn clock waits")
	scene.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(scene.overlays.kind == "pause", "Coming back waits for the player")
	button(scene.overlays.layer, "CONTINUAR").pressed.emit()
	check(not scene.overlays.is_open() and not scene.paused, "CONTINUAR resumes")
	scene.set_focused(false)
	key(scene, KEY_ESCAPE)
	check(not scene.overlays.is_open(), "ESC resumes too")
	scene.start_match()
	check(scene.overlays.kind == "pause", "A battle that starts out of focus waits")
	scene.set_focused(true)
	scene.close_overlay()
	# Exit confirmation.
	key(scene, KEY_ESCAPE)
	var shift: int = scene.options.sfx
	scene.options.sfx = 7
	scene.overlays.options_popup.quit_requested.emit()
	check(scene.screen == "match" and scene.overlays.kind == "quit" and scene.paused, "QUIT asks first and keeps the battle paused")
	check(scene.options.sfx == shift, "The options preview is dropped")
	button(scene.overlays.layer, "CONTINUAR JOGANDO").pressed.emit()
	check(scene.screen == "match" and not scene.overlays.is_open(), "The match goes on")
	# Shake.
	scene.options.screen_shake = false
	scene.shake = 0.0
	scene.model.events.append({"type": "explosion", "position": Vector2(500, 500), "radius": 20.0, "weapon": 0, "vehicle": 2, "actor": 0, "removed": 0, "angle": 0.0})
	scene.consume_events()
	check(scene.shake == 0.0, "No shake when the option is off")
	scene.options.screen_shake = true
	# SS badge.
	scene.model.actors[0].ss_lock = 3
	scene.update_hud()
	check(scene.ss_count.text == "3", "The SS button counts the turns left")
	check(scene.hud_state().plus, "The enhanced HUD is on by default")
	scene.options.hud_plus = false
	scene.update_hud()
	check(scene.ss_count.text == "" and not scene.hud_state().plus, "Off removes the extras")
	scene.options.hud_plus = true
	scene.model.actors[0].ss_lock = 0
	scene.update_hud()
	check(scene.ss_count.text == "", "No count when the SS is ready")
	# Full screen.
	var was: bool = scene.options.fullscreen
	key(scene, KEY_F11)
	check(scene.options.fullscreen != was, "F11 switches the window mode")
	check(JsonStore.read_dict(SAVED).fullscreen == scene.options.fullscreen, "F11 is saved")
	key(scene, KEY_F11)
	# Rematch.
	scene.cpu_difficulty = 2
	scene.start_match()
	var xp: int = scene.profile.xp
	finish_with(scene, 1)
	check(scene.profile.xp - xp == 160, "The scene awards the XP of the level")
	var session: String = scene.model.session_id
	button(scene.overlays.layer, "JOGAR DE NOVO").pressed.emit()
	check(scene.screen == "match" and scene.model.session_id != session and scene.model.phase != Match.PHASE_FINISHED, "Play again starts another match")
	check(not scene.overlays.is_open() and not scene.paused, "The result does not come back over the rematch")
	key(scene, KEY_ESCAPE)
	scene.overlays.options_popup.quit_requested.emit()
	button(scene.overlays.layer, "SAIR DA PARTIDA").pressed.emit()
	check(scene.screen == "menu" and not scene.overlays.is_open(), "Confirming leaves for the room")
	# Leave a room behind for check_restore.
	scene.vehicle = 1
	scene.cpu_vehicle = 3
	scene.player_random = false
	scene.cpu_random = false
	scene.room_map_id = "random"
	scene.room_mode = "jewel"
	scene.cpu_difficulty = 0
	scene.set_weather("all")
	scene.show_lobby()
	close_game(scene)

func check_restore() -> void:
	var scene = open_game()
	check(scene.vehicle == 1 and scene.cpu_vehicle == 3 and scene.room_map_id == "random" and scene.room_mode == "jewel" and
		scene.cpu_difficulty == 0 and scene.weather_mode == "all", "The room comes back after a restart")
	close_game(scene)
	var data: Dictionary = JsonStore.read_dict(SAVED)
	data.room = {"vehicle": 999, "cpu_vehicle": "x", "map": "nowhere", "mode": 4, "difficulty": "x", "weather": "hail", "player_random": 1}
	JsonStore.write_atomic(SAVED, data)
	scene = open_game()
	check(scene.vehicle in Match.PLAYABLE_VEHICLES and scene.cpu_vehicle == -1 and scene.room_map_id != "nowhere" and
		scene.room_mode == "solo" and scene.cpu_difficulty == 1 and scene.weather_mode == "original" and not scene.player_random, "Unknown choices keep the defaults")
	close_game(scene)

func check_cpu() -> void:
	var model = Match.new()
	model.start(2, 2, 7)
	model.pass_turn()
	model.active = 1
	for sample in [[1, 5.0], [2, 3.0], [3, 1.75], [4, 1.0], [9, 1.0], [0, 1.0]]:
		model.actors[1].turns = sample[0]
		check(CpuTactics.aim_scale(model) == sample[1], "Accurate CPU, own turn %d: error x%s" % sample)
	model.actors[1].turns = 1
	for level in [0, 1]:
		model.difficulty = level
		check(CpuTactics.aim_scale(model) == 1.0, "Level %d keeps its own error" % level)
	check(CpuTactics.choose([40.0, 20.0]) == 1 and CpuTactics.choose([40.0, 20.0], CpuTactics.EASY_MOVE_GAIN) == 0, "The easy CPU needs a larger gain to walk")
	model.actors[1].items = [{"id": "energy_up_1", "used": false}]
	model.actors[1].hp = 100
	model.active = 1
	check(CpuTactics.heal_slot(model) == 0, "The normal CPU heals")
	model.difficulty = 0
	check(CpuTactics.heal_slot(model) == -1, "The easy CPU does not use items")

func check_text() -> void:
	var english = load("res://locales/en.gd").MESSAGES
	for id in Items.DEFINITIONS:
		check(english.has(Items.definition(id).description), "Item %s has an English description" % id)
	TranslationServer.set_locale("en")
	check(I18n.text("SUA VEZ") == "YOUR TURN", "The new texts exist in English")
	TranslationServer.set_locale("pt_BR")
