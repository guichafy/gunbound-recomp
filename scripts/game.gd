extends Node2D
## Presentation and input. Combat outcomes belong exclusively to MatchModel.

const I18n = preload("res://scripts/i18n.gd")
const Match = preload("res://scripts/match.gd")
const TurnActions = preload("res://scripts/turn_actions.gd")
const CpuTurn = preload("res://scripts/cpu_turn.gd")
const MenuScreen = preload("res://scripts/menu_screen.gd")
const LobbyScreen = preload("res://scripts/lobby_screen.gd")
const Combat = preload("res://scripts/combat.gd")
const ClassicSprite = preload("res://scripts/classic_sprite.gd")
const AvatarShop = preload("res://scripts/avatar_shop.gd")
const ShopModel = preload("res://scripts/avatar_shop_model.gd")
var shop
const PlatformLayout = preload("res://scripts/platform_layout.gd")
const TouchControls = preload("res://scripts/touch_controls.gd")
const TouchInput = preload("res://scripts/touch_input.gd")
const PlatformLifecycle = preload("res://scripts/platform_lifecycle.gd")
var android_test := false
var lifecycle := PlatformLifecycle.new()
const AndroidSurfaceGuard := preload("res://scripts/android_surface_guard.gd")
var surface_guard: AndroidSurfaceGuard
var touch := TouchInput.new()
var touch_move := 0
var touch_aim := 0
var camera_mode := false
var touch_selector := ""
var touch_mouse_consumed := false
var presentation := Transform2D.IDENTITY
var platform_matte: Node2D
var touch_layer: Node2D
var touch_turn := -1
var platform_safe := Rect2(0,0,1280,800)
var platform_pixels_per_dp := 2.0
var keyboard_height := 0
var platform_save_failed := false
func android_enabled() -> bool:
	return android_test or OS.has_feature("android")
var actor_avatars: Array = []
var gold_reward := 0
const Profile = preload("res://scripts/profile.gd")
const UIFactory = preload("res://scripts/ui.gd")
const Sound = preload("res://scripts/sound.gd")
const BattleArt = preload("res://scripts/battle_art.gd")
const MobileLooks = preload("res://scripts/mobile_looks.gd")
const BetaArt = preload("res://scripts/mobile_beta_art.gd")
const SpritePose = preload("res://scripts/sprite_pose.gd")
const Maps = preload("res://scripts/maps.gd")
const MatchConfig = preload("res://scripts/match_config.gd")
const MapChoice = preload("res://scripts/map_choice.gd")
const Art = preload("res://scripts/design/art.gd")
const Scenery = preload("res://scripts/design/scenery.gd")
const MapArt = preload("res://scripts/map_art.gd")
var map_art = MapArt.new()
const WeatherArt = preload("res://scripts/weather_art.gd")
const HudArt = preload("res://scripts/hud_art.gd")
const ClientAudio = preload("res://scripts/client_audio.gd")
const JewelArt = preload("res://scripts/jewel_art.gd")
const ClassicRanks = preload("res://scripts/classic_ranks.gd")
const Options = preload("res://scripts/options.gd")
const OptionsPopup = preload("res://scripts/options_popup.gd")
const Mobiles = preload("res://scripts/mobiles.gd")
const WindowMode = preload("res://scripts/window_mode.gd")
const AimControl = preload("res://scripts/aim_control.gd")
const CameraRig = preload("res://scripts/camera_rig.gd")
const MatchOverlay = preload("res://scripts/match_overlay.gd")
const ItemArt = preload("res://scripts/item_art.gd")
const ItemBar = preload("res://scripts/item_bar.gd")
const SelectItemPopup = preload("res://scripts/select_item_popup.gd")
const Items = preload("res://scripts/items.gd")
var hud = HudArt.new()
var jewel_art = JewelArt.new()
var screen_hud: Node2D
var item_art = ItemArt.new()
var item_bar = ItemBar.new(item_art)
var weather_art = WeatherArt.new()
var art = BattleArt.new()
var ui = UIFactory.new()
var model = Match.new()
## TurnActions in training, LanMatch.Actions in a network match.
var player_turn
var profile = null
var account_id := ""
# PopupGameOptions values; saved next to the profile (tests isolate both).
var options
var sound = null
var screen := "lobby"
var root: Control
var background: Texture2D
var map_backgrounds := {}
const VIEW_SIZE := CameraRig.VIEW_SIZE
var rig := CameraRig.new()
var aim := AimControl.new()
# Help, options, items, pause and result: the open layer lives in MatchOverlay.
var overlays := MatchOverlay.new()
var dragging := false
var pan_mask := MOUSE_BUTTON_MASK_LEFT
# Lobby (entrada) e sala 1×1. Os controles vivem nesses objetos, não na cena.
const LanScreens = preload("res://scripts/lan_screens.gd")
var lan := LanScreens.new(self)
var lobby = null
var menu = null
# A loja volta para a tela que a abriu (lobby ou sala).
var shop_return := "lobby"
const RoomChoice = preload("res://scripts/room_choice.gd")
const MatchLoading = preload("res://scripts/match_loading.gd")
const LoadingView = preload("res://scripts/loading_view.gd")
var art_stale := false
# What the art objects above were built with; the first sync may rebuild them.
var drawn_new := false
const Kit = preload("res://scripts/design/kit.gd")
var room_random_sprite = preload("res://scripts/room_random_sprite.gd").new()
var player_random := false
var cpu_random := false
var room_mode := "solo"
var loading_config: Dictionary = {}
var loading_elapsed := 0.0
var loading_view: Control = null
var room_map_id := Maps.DEFAULT
var room_rng := RandomNumberGenerator.new()
var impact_rng := RandomNumberGenerator.new()
var vehicle := 2
# -1 follows Mobiles.opponent. A room pick stores that mobile until changed.
var cpu_vehicle := -1
var cpu_difficulty := 1
# Training option: the map's original weather preset or every effect (Thor included).
var weather_mode := "original"
# Match RNG seed; -1 draws a new one. Tests pin it to replay a scene (REQ-12).
var match_seed := -1
var paused := false
# Desktop focus and the window mode in use (ADR-179).
var focused := true
## Test API (test_lan_scene): times the player was called back to the window.
var attention_calls := 0
var window_fullscreen := true
var elapsed := 0.0
# CPU turn (REQ-32): worker-thread aim search, presentation wait, fire.
var cpu := CpuTurn.new()
# Who opens the next match: Match.RANDOM_OPENING in play (ADR-076); tests pin a side.
var opening := Match.RANDOM_OPENING
var reward := 0
var result_wait := -1.0
var effects: Array = []
# Raon T1 afterimages still draining after their shell left the model (ADR-118/120).
var lingering: Array = []
var floating: Array = []
var shake := 0.0
var fire_button: Button
var pass_button: TextureButton
var options_button: TextureButton
var flip_button: Button
var move_left: Button
var move_right: Button
var weapon_buttons: Array[TextureButton] = []
# Own turns until the SS returns (HUD ampliado).
var ss_count: Label
var queue_entries: Array = []
# New battle bodies being read behind the loading screen.
var battle_sheets: Array = []
# One sprite per mobile, from the presentation catalog (ADR-081).
var sprites := initial_sprites(OS.has_feature("android"))

static func initial_sprites(android: bool) -> Dictionary:
	return {} if android else build_sprites()

static func build_sprites(ids: Array = []) -> Dictionary:
	if ids.is_empty():ids=MobileLooks.ids()
	var result := {}
	for vehicle_id in ids:
		var look: Dictionary = MobileLooks.look(vehicle_id)
		var sprite = load(look.sprite).new()
		if sprite.has_method("setup"):
			sprite.setup(str(look.kind))
			sprite.rear = bool(Mobiles.definition(vehicle_id).get("rear", false))
		result[vehicle_id] = sprite
	return result

## Android keeps the visible pair, with the same original/HD resources and EPA.
## Populate before BattleArt.reset so native pose metadata is already available.
func prepare_sprites(ids: Array) -> void:
	if android_enabled():
		for id in sprites.keys():
			if id not in ids:sprites.erase(id)
	for id in ids:sprite_for(int(id))

func _ready() -> void:
	if android_enabled():
		get_tree().auto_accept_quit=false
		get_tree().quit_on_go_back=false
		# Window emits Back locally; WM notifications do not reach child nodes.
		get_window().go_back_requested.connect(handle_back)
		get_viewport().size_changed.connect(fit_platform)
		fit_platform()
	# Official release templates disable --script. Select the package smoke at
	# runtime and inject its temporary profile before any normal profile read.
	if OS.get_cmdline_user_args().has("--ci-smoke"):
		var smoke = load("res://scripts/ci/android_smoke.gd" if OS.has_feature("android") else "res://scripts/ci/smoke.gd").new()
		if not smoke.prepare(self):
			smoke.free()
			get_tree().quit(1)
			return
		get_tree().root.add_child.call_deferred(smoke)
	room_rng.randomize()
	impact_rng.randomize()
	# HUD HD sprites (3×) are drawn smaller than their pixels; mipmaps keep 1 px borders.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	background = load("res://assets/art/background.png")
	if profile == null:
		profile = Profile.new()
	profile.load_profile()
	if not account_id.is_empty():
		profile.nickname = account_id
	profile.grant_test_funds()
	profile.grant_offline_avatars()
	if options == null:
		options = Options.new(profile.path.get_basename() + "-options.json")
		options.load_options()
	window_fullscreen = options.fullscreen
	restore_room()
	aim.drag_rng.randomize()
	if sound == null:
		sound = Sound.new()
	if sound.get_parent() != self:
		add_child(sound)
	apply_options()
	overlays.opened.connect(_on_overlay_opened)
	overlays.closed.connect(_on_overlay_closed)
	show_lobby()

## An overlay pauses the match, drops a charge and locks the Options button.
func _on_overlay_opened(kind: String) -> void:
	if android_enabled():cancel_platform_input("overlay")
	aim.charging = false
	# A network match goes on behind the window (REQ-LAN-5).
	paused = lan.battle == null
	if is_instance_valid(options_button):
		options_button.disabled = kind == "options"

## Closing resumes; after the match ends, the result comes back.
func _on_overlay_closed() -> void:
	paused = false
	if screen=="lobby" and lobby!=null:
		lobby.refresh_settings(profile.nickname,version())
	if is_instance_valid(options_button):
		options_button.disabled = false
	if screen == "match" and model.phase == Match.PHASE_FINISHED:
		show_result()

func replace_root() -> void:
	if android_enabled():
		cancel_platform_input("screen")
		camera_mode=false
		touch_layer=null
	# Private world-effect canvases belong to Game, not to the replaced UI.
	weather_art.clear_beams()
	weather_art.native_thor_art.clear()
	for sprite in sprites.values():
		if sprite.has_method("clear_projectiles"):
			sprite.clear_projectiles()
		if sprite.has_method("clear_hull_glow"):
			sprite.clear_hull_glow()
	screen_hud = null
	if is_instance_valid(root):
		remove_child(root)
		root.queue_free()
	root = Control.new()
	# World/RID effects z0, screen HUD z1, interactive UI z2.
	root.z_index = 2
	root.size = Vector2(1280, 800)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	overlays.attach(root, options)
	paused = false
	aim.charging = false

func read_room_nickname() -> bool:
	if screen != "menu" or menu == null or not is_instance_valid(menu.nickname_input):
		return false
	if account_id.is_empty():
		profile.nickname = profile.clean_nickname(menu.nickname_input.text)
	return true

## Drops the room controls after replace_root has queued them for deletion.
func _clear_front() -> void:
	# A loading that was abandoned drops its sheets.
	take_battle_sheets()
	jewel_art.glow.clear()
	if overlays.kind=="settings":
		overlays.close()
	if read_room_nickname():
		profile.save_profile()
	weather_art.clear_beams()
	cpu.discard()
	result_wait = -1.0
	effects.clear()
	lingering.clear()
	floating.clear()
	if screen == "menu":
		remember_room()
	replace_root()
	menu = null
	lobby = null

func show_lobby() -> void:
	_clear_front()
	screen = "lobby"
	apply_mobile_art()
	model.phase = Match.PHASE_MENU
	sound.request_music(Sound.LOBBY_MUSIC)
	lobby = LobbyScreen.new()
	lobby.build(root, ui, {"version": version(), "nickname": profile.nickname, "level": profile.level(),
		"rank": profile.rank, "xp": profile.xp, "gold": profile.gold, "cash": profile.cash},
		{"create": lan.show_create, "join": lan.join, "go_to": lan.show_address, "filter": lan.refresh_rooms, "network": lan.available(), "show_shop": show_shop, "quit": quit_game, "settings": show_lobby_settings})
	lan.enter_lobby()
	queue_redraw()

## The training room, or the network room when `lan` passes its screen.
func show_menu(network_room = null, network_actions: Dictionary = {}, network_info: Dictionary = {}) -> void:
	if network_room == null:
		lan.stop()
	_clear_front()
	loading_config = {}
	screen = "menu"
	apply_mobile_art()
	model.phase = Match.PHASE_MENU
	# The room keeps ready.mp3 through its popups and the loading screen.
	sound.request_music(Sound.ROOM_MUSIC)
	menu = MenuScreen.new() if network_room == null else network_room
	var info := {"version": version(), "nickname": profile.nickname, "difficulty": cpu_difficulty,
		"map_id": room_map_id, "weather_mode": weather_mode, "weather_label": weather_label(), "items_label": items_label(),
		"items": options.items.duplicate(), "rank": profile.rank, "level": profile.level(), "xp": profile.xp, "wins": profile.wins,
		"cpu_vehicle": resolved_cpu_id(), "item_art": item_art, "mode": room_mode}
	info.merge(network_info, true)
	var callbacks := {"select_map": select_map, "select_vehicle": select_vehicle, "select_cpu_vehicle": select_cpu_vehicle, "select_difficulty": func(index: int): cpu_difficulty = index,
		"set_weather": set_weather, "set_mode": set_room_mode, "show_items": show_items, "start": begin_loading, "show_shop": show_shop,
		"show_help": show_help, "leave": show_lobby, "commit_items": commit_items,
		"options": options, "apply_options": apply_options, "save_settings": save_front_settings, "remember": remember_room, "weather_label": weather_label}
	callbacks.merge(network_actions, true)
	menu.build(root, ui, info, callbacks)
	menu.nickname_input.editable = account_id.is_empty()
	menu.figures.paint = draw_room_figures
	menu.show_vehicle(vehicle)
	if player_random:
		menu.show_random("player")
	if cpu_random:
		menu.show_random("cpu")
	menu.figures.queue_redraw()
	queue_redraw()

## The room comes back as it was left (ADR-179). Stored apart from the open
## settings, so a preview is never saved here.
func remember_room() -> void:
	var next := {"vehicle": vehicle, "cpu_vehicle": cpu_vehicle, "player_random": player_random, "cpu_random": cpu_random,
		"map": room_map_id, "mode": room_mode, "difficulty": cpu_difficulty, "weather": weather_mode}
	if next != options.room:
		options.save_value("room", next)

## Unknown mobiles, maps and values from another version keep the default.
func restore_room() -> void:
	var saved: Dictionary = options.room
	if saved.is_empty():
		return
	var JsonStore = preload("res://scripts/json_store.gd")
	var id := JsonStore.read_int(saved, "vehicle", -1, 1000, -1)
	if id in Match.PLAYABLE_VEHICLES:
		vehicle = id
	id = JsonStore.read_int(saved, "cpu_vehicle", -1, 1000, -1)
	if id in Match.PLAYABLE_VEHICLES:
		cpu_vehicle = id
	player_random = saved.get("player_random") is bool and saved.player_random
	cpu_random = saved.get("cpu_random") is bool and saved.cpu_random
	if saved.get("map") is String and (saved.map == "random" or Maps.is_available(saved.map)):
		room_map_id = saved.map
	room_mode = "jewel" if saved.get("mode") is String and saved.mode == "jewel" else "solo"
	cpu_difficulty = JsonStore.read_int(saved, "difficulty", 0, 2, cpu_difficulty)
	weather_mode = "all" if saved.get("weather") is String and saved.weather == "all" else "original"

func quit_game() -> void:
	get_tree().quit()

## Single source of the version: application/config/version (ADR-081).
static func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))

func show_shop() -> void:
	read_room_nickname()
	if not profile.save_profile():
		return
	if screen == "lobby" or screen == "menu":
		shop_return = screen
	if screen == "menu":
		remember_room()
	cpu.discard()
	# The store plays channel.mp3 too: from the lobby it carries on.
	sound.request_music(Sound.LOBBY_MUSIC)
	replace_root()
	menu = null
	lobby = null
	screen = "shop"
	shop = AvatarShop.new()
	root.add_child(shop)
	shop.setup(self,ShopModel.new(profile))
	queue_redraw()

## Volta à tela que abriu a loja (lobby ou sala).
func leave_shop() -> void:
	var back := shop_return
	shop_return = "lobby"
	if back == "menu":
		show_menu()
	else:
		show_lobby()

## Training option: the map's original weather weights or every effect.
## The room popup sets the mode on Accept; it does not flip a live button.
func set_weather(mode: String) -> String:
	weather_mode = "all" if mode == "all" else "original"
	return weather_label()

func toggle_weather() -> String:
	return set_weather("all" if weather_mode == "original" else "original")

func weather_label() -> String:
	return I18n.text("Clima: ") + I18n.text("original do mapa" if weather_mode == "original" else "todos (Thor)")

## The mobile the machine will drive. An explicit pick wins over the pairing.
func resolved_cpu_id() -> int:
	return cpu_vehicle if cpu_vehicle >= 0 else Mobiles.opponent(vehicle)

func select_vehicle(index: int) -> void:
	if index==RoomChoice.RANDOM:
		player_random = true
		if menu != null:
			menu.show_random("player")
		queue_redraw()
		return
	player_random = false
	index = Match.normalize_vehicle(index)
	vehicle = index
	if menu != null and is_instance_valid(menu.vehicle_info):
		menu.show_vehicle(index)
		if cpu_vehicle < 0 and not cpu_random:
			menu.show_cpu(Mobiles.opponent(vehicle))
	queue_redraw()

func select_cpu_vehicle(index: int) -> void:
	if index==RoomChoice.RANDOM:
		cpu_random = true
		if menu != null:
			menu.show_random("cpu")
		queue_redraw()
		return
	cpu_random = false
	cpu_vehicle = Match.normalize_vehicle(index)
	if menu != null and is_instance_valid(menu.cpu_mobile):
		menu.show_cpu(cpu_vehicle)
	queue_redraw()

## Room Start. Resolves Random, shows where the two pilots spawn, then enters.
func set_room_mode(value: String) -> void:
	if screen != "menu":
		return
	room_mode = "jewel" if value == "jewel" else "solo"
	if menu != null:
		menu.show_mode(room_mode)

func training_config(player_id: int, cpu_id: int, context: Dictionary = {}) -> Dictionary:
	var equipment: Dictionary = profile.equipped_set()
	var player := MatchConfig.participant(player_id, MatchConfig.LOCAL, {
		"name": profile.nickname.left(12), "items": options.items, "equipment": equipment,
		"attributes": profile.attributes, "bonuses": profile.equipment_bonuses(equipment),
	})
	var opponent := MatchConfig.participant(cpu_id, MatchConfig.CPU, {
		# ADR-168 (adaptation): the CPU carries the room's default loadout.
		"name": "CPU", "equipment": profile.catalog.defaults(0), "items": Items.DEFAULT_LOADOUT,
	})
	return MatchConfig.resolve(player, opponent, {
		"seed": match_seed, "mode": room_mode, "weather": weather_mode,
		"map_id": context.get("map_id", room_map_id), "spawns": context.get("spawns", []),
		"opening": opening, "difficulty": cpu_difficulty,
	})

func resolve_training(loading: bool) -> Dictionary:
	# Preserve both draw orders. Direct Random starts draw the map first,
	# loading draws mobiles first. Direct fixed maps use the match RNG.
	var context := {}
	if not loading and room_map_id == "random":
		context = MapChoice.resolve(room_map_id, room_rng)
		if context.is_empty():
			return {}
	var player_id := RoomChoice.roll(room_rng) if player_random else vehicle
	var cpu_id := cpu_vehicle if cpu_vehicle >= 0 else Mobiles.opponent(player_id)
	if cpu_random:
		cpu_id = RoomChoice.roll(room_rng)
	if loading:
		context = MapChoice.resolve(room_map_id, room_rng)
		if context.is_empty():
			return {}
	return training_config(player_id, cpu_id, context)

func begin_loading() -> void:
	if screen != "menu" or menu == null or not is_instance_valid(menu.stage):
		start_match()
		return
	if read_room_nickname():
		profile.save_profile()
		menu.player_name.text = profile.nickname
	remember_room()
	open_loading(resolve_training(true))

## Shared by training and network matches: `config` is already resolved.
func open_loading(config: Dictionary) -> void:
	loading_config = config
	if loading_config.is_empty():
		menu.status_line.text = I18n.text("Recursos do mapa indisponíveis")
		return
	var context: Dictionary = loading_config.map
	if room_map_id == "random":
		menu.refresh_map(context.map_id)
	loading_elapsed = 0.0
	screen = "loading"
	# The Random card is known here. This screen still draws only the idle; the
	# battle bodies load behind it.
	apply_mobile_bodies()
	if options.new_graphics:
		for id in shown_mobiles():
			battle_sheets.append_array(BetaArt.request(str(MobileLooks.look(id).beta)))
	menu.present_loading()
	loading_view = LoadingView.new()
	menu.stage.add_child(loading_view)
	loading_view.configure(Maps.get_map(context.map_id))
	var pilots: Array = loading_config.participants
	loading_view.show_marks(context.world_width, context.spawns, PackedStringArray(pilots.map(func(pilot): return pilot.name)), loading_config.teams)
	queue_redraw()

func select_map(id: String) -> void:
	if screen!="menu":return
	if id!="random" and not Maps.is_available(id):return
	room_map_id = id
	if menu!=null:menu.refresh_map(id)

## Waits for the bodies asked by the loading; they live while the result is held.
## load_threaded_get runs pending redraws, so nothing may be half changed here and
## a nested call must find the list empty.
func take_battle_sheets() -> Array:
	var paths := battle_sheets
	battle_sheets = []
	return paths.map(func(path): return ResourceLoader.load_threaded_get(path))

func start_match() -> void:
	# Held until the sprites take them from the cache below.
	var _sheets := take_battle_sheets()
	# Loading already saved the room nickname before hiding the controls.
	if read_room_nickname() or (screen == "loading" and not profile.last_save_ok):
		profile.save_profile()
	var config := loading_config if screen == "loading" else resolve_training(false)
	model.seat = lan.my_seat()
	if not model.start_config(config):
		return
	var pilots: Array = config.participants
	if lan.plan.is_empty():
		vehicle = pilots[0].vehicle
		if cpu_random:
			cpu_vehicle = pilots[1].vehicle
	else:
		lan.begin_battle()
	screen = "match"
	loading_view = null
	item_art.clear()
	actor_avatars = pilots.map(func(pilot): return pilot.equipment)
	# The map's stage track; the result window keeps it until OK returns to the room.
	sound.request_music(sound.battle_music(int(Maps.get_map(model.map_id).get("client_stage", 0))))
	prepare_sprites(model.actors.map(func(actor): return int(actor.vehicle)))
	apply_mobile_art()
	art.bind_sprites(sprites)
	art.reset(model.actors)
	rig.manual = false
	dragging = false
	rig.last_impact = Vector2.INF
	rig.position = clamp_camera(camera_goal())
	weather_art.reset(Maps.get_map(model.map_id))
	map_art.prepare(Maps.get_map(model.map_id))
	reward = 0
	gold_reward = 0
	result_wait = -1.0
	aim.angle = clampf(45.0, model.aim_limits(model.seat).x, model.aim_limits(model.seat).y)
	aim.power = 0.0
	aim.weapon = 0
	aim.charging = false
	cpu.reset()
	effects.clear()
	lingering.clear()
	floating.clear()
	replace_root()
	build_hud()
	consume_events()
	update_hud()
	if lan.battle != null:
		show_focus_warning(not focused)
	elif not focused:
		overlays.show_focus_pause(self)

## "Jogar de novo": the room choices again, with a new draw.
func rematch() -> void:
	if screen == "match" and model.phase == Match.PHASE_FINISHED:
		start_match()

func build_hud() -> void:
	# Native two-band interface: visual and input rectangles share Layout.
	hud.reset(model)
	screen_hud = Node2D.new()
	screen_hud.name = "ScreenHud"
	screen_hud.z_index = -1
	screen_hud.draw.connect(_draw_screen_hud)
	root.add_child(screen_hud)
	var hud_boxes := [HudArt.Layout.HEADER,HudArt.Layout.FOOTER]
	if model.mode=="jewel":hud_boxes.append(HudArt.Layout.JEWEL_PANEL)
	for box in hud_boxes:
		var blocker := Control.new()
		blocker.position = box.position
		blocker.size = box.size
		blocker.mouse_filter = Control.MOUSE_FILTER_STOP
		root.add_child(blocker)
	# Shot strength selector: a draggable reference marker (does not set the power).
	var selector := Control.new()
	var area: Rect2 = hud.strength_rect().grow_individual(0, 8, 0, 8)
	selector.position = area.position
	selector.size = area.size
	selector.mouse_filter = Control.MOUSE_FILTER_STOP
	selector.gui_input.connect(func(event: InputEvent):
		if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			hud.set_selector_from_screen(selector.position.x + event.position.x)
	)
	root.add_child(selector)
	weapon_buttons.clear()
	for index in range(Mobiles.weapon_count(model.actors[model.seat].vehicle)):
		var button: TextureButton = hud.make_button(root, "shot", index)
		button.pressed.connect(func(): select_weapon(index))
		ui.dica(button, I18n.text("%s · atraso %d") % [I18n.text(model.weapon_rules(model.seat, index).name), model.weapon_rules(model.seat, index).delay], 226.0) # à direita da fila de turnos
		weapon_buttons.append(button)
	ss_count = ui.label(weapon_buttons[Match.SPECIAL_WEAPON], "", Vector2(34, 2), Vector2(20, 22), 17, Color.WHITE, true)
	ss_count.name = "SsCount"
	ss_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ss_count.add_theme_constant_override("outline_size", 6)
	ss_count.add_theme_color_override("font_outline_color", Color.BLACK)
	options_button = hud.make_button(root, "options")
	ui.dica(options_button, "Configurações (ESC / P)")
	options_button.pressed.connect(show_options)
	pass_button = hud.make_button(root, "skip")
	ui.dica(pass_button, "Passar o turno (F8)")
	pass_button.pressed.connect(pass_turn)
	# Discreet extras for mouse/touch play; the original only has the keyboard.
	var extras := Vector2(1062, (HudArt.Layout.JEWEL_PANEL.position.y if model.mode=="jewel" else HudArt.Layout.FOOTER.position.y) - 40)
	move_left = ui.button(root, "←", extras, Vector2(40, 32), func(): pass)
	move_right = ui.button(root, "→", extras + Vector2(44, 0), Vector2(40, 32), func(): pass)
	flip_button = ui.button(root, "F", extras + Vector2(88, 0), Vector2(36, 32), flip)
	fire_button = ui.button(root, "●", extras + Vector2(128, 0), Vector2(78, 32), func(): pass, true)
	fire_button.tooltip_text = "Segure para carregar e solte para disparar (ou Espaço)"
	fire_button.button_down.connect(begin_charge)
	fire_button.button_up.connect(release_charge)
	for button in [move_left, move_right, flip_button, fire_button]:
		button.add_theme_font_size_override("font_size", 15)
		button.modulate = Color(1, 1, 1, 0.82)
	item_bar.build(self, root)
	select_weapon(0)
	if android_enabled():build_touch_controls()

## Test API (test_refinement_scene, test_hud): the Delayboard entries shown now.
func displayed_queue() -> Array:
	return queue_entries

func animation_state(index: int) -> String:
	return art.state_name(model, index, aim.charging, cpu.charging(model))

func player_can_act() -> bool:
	if android_enabled() and effective_paused():return false
	return screen == "match" and not paused and not (lan.battle != null and overlays.is_open()) and player_turn != null and player_turn.available()

func select_weapon(index: int) -> void:
	if not player_can_act() or index < 0 or index >= Mobiles.weapon_count(model.actors[model.seat].vehicle):
		return
	if Match.SPECIAL_WEAPON == index and not model.can_use_special(model.seat):
		return
	aim.weapon = index
	var limits: Vector2 = model.aim_limits(model.seat, aim.weapon)
	aim.angle = clampf(aim.angle, limits.x, limits.y)
	for j in range(weapon_buttons.size()):
		hud.style_button(weapon_buttons[j], j == index)

func cycle_weapon() -> void:
	# ShotButton.UpdateKeyboard: Tab moves to the next shot, skipping a disabled SS.
	var next := (aim.weapon + 1) % Mobiles.weapon_count(model.actors[model.seat].vehicle)
	if next == Match.SPECIAL_WEAPON and not model.can_use_special(model.seat):
		next = 0
	select_weapon(next)

func begin_charge() -> void:
	aim.begin_charge(self)

func release_charge() -> void:
	aim.release_charge(self)

func begin_drag(x: float) -> void:
	aim.begin_drag(self, x)

func update_drag(x: float, relative_x: float) -> void:
	aim.update_drag(x, relative_x)

func release_drag() -> void:
	aim.release_drag(self)

## HUD.UseItemAction on the own turn: the match validates and applies the item;
## DisableSS moves an SS selection to the second shot.
func use_item(slot: int) -> bool:
	if not player_can_act() or not player_turn.use_item(slot):
		return false
	if aim.weapon == Match.SPECIAL_WEAPON:
		select_weapon(1)
	return true

func pass_turn() -> void:
	if player_can_act():
		aim.charging = false
		player_turn.pass_turn()

func shoot() -> void:
	if player_can_act():
		aim.charging = false
		if player_turn.fire(aim.angle, aim.power, aim.weapon):
			hud.previous_power = aim.power
			hud.previous_angle = hud.hud_angle(model, aim.angle, aim.weapon, model.seat)

func flip() -> void:
	if player_can_act():
		player_turn.flip()

func _process(delta: float) -> void:
	lan.poll(delta)
	if android_enabled():
		var height := DisplayServer.virtual_keyboard_get_height() if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) else 0
		if height!=keyboard_height:
			keyboard_height=height
			fit_platform()
		if effective_paused():return
		if screen=="match" and touch_turn!=model.total_turns:
			cancel_platform_input("turn")
			camera_mode=false
			touch_turn=model.total_turns
	if is_instance_valid(platform_matte):platform_matte.queue_redraw()
	refresh_art()
	fit_front()
	if not paused:
		elapsed += minf(delta, 0.1)
	queue_redraw()
	if screen == "loading":
		_tick_loading(delta)
		return
	if screen == "menu" and menu != null and is_instance_valid(menu.figures):
		menu.figures.queue_redraw()
	if screen != "match" or paused:
		return
	var frame_delta := minf(delta, 0.1)
	if player_can_act():
		var direction := float(touch_move) if android_enabled() else 0.0
		if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT) or move_left.is_pressed():
			direction -= 1.0
		if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT) or move_right.is_pressed():
			direction += 1.0
		if not is_zero_approx(direction) or lan.battle != null:
			player_turn.move(direction, frame_delta)
		update_aim_keys(frame_delta)
		aim.tick(self, frame_delta)
	elif lan.battle != null and player_turn != null:
		player_turn.move(0.0, frame_delta)
	hud.update_movement(bool(hud_state().moving))
	hud.tick(frame_delta, model, sound)
	item_art.tick(frame_delta)
	var shells_before: Array = model.projectiles.duplicate()
	if lan.battle != null:
		lan.battle.advance(delta)
	else:
		model.tick(frame_delta)
	collect_lingering(shells_before)
	weather_art.tick(frame_delta, model)
	art.tick(model, frame_delta, aim.charging, aim.weapon, cpu.charging(model), cpu.weapon())
	consume_events()
	cpu.tick(model, frame_delta)
	for i in range(effects.size() - 1, -1, -1):
		effects[i].age += frame_delta
		if effects[i].age > 1.5:
			effects.remove_at(i)
	for i in range(lingering.size() - 1, -1, -1):
		lingering[i].age += frame_delta
		if lingering[i].age > ClassicSprite.NATIVE_TRAIL_LEVELS * Combat.STEP:
			lingering.remove_at(i)
	for i in range(floating.size() - 1, -1, -1):
		floating[i].age += frame_delta
		if floating[i].age > 1.5:
			floating.remove_at(i)
	update_camera(frame_delta)
	shake = maxf(0.0, shake - frame_delta * 24.0)
	if result_wait >= 0.0:
		result_wait -= frame_delta
		if result_wait < 0.0:
			show_result()
	update_hud()

func _exit_tree() -> void:
	lan.stop()
	cpu.discard()

func update_aim_keys(delta: float) -> void:
	if android_enabled():aim.update_direction(self,touch_aim,delta)
	else:aim.update_keys(self, delta)

func step_angle(direction: int) -> void:
	aim.step_angle(self, direction)

func actor_context(index: int) -> Dictionary:
	var cpu_weapon := cpu.weapon(int(model.last_shots[index].get("weapon", 0)))
	return {
		"charging": aim.charging,
		"cpu_charging": cpu.charging(model),
		"player_weapon": aim.weapon,
		"cpu_weapon": cpu_weapon,
		"avatar_context": {"equipment":actor_avatars[index],"age":elapsed} if index<actor_avatars.size() else {},
		"atlas": sprite_for(int(model.actors[index].vehicle)),
		"elapsed": elapsed,
		"shadow": ui.box(Color(0.02, 0.04, 0.1, 0.28), 10),
	}

## Test API (test_mage_scene, test_bigfoot): atlas frame drawn for an actor.
func actor_frame(index: int) -> int:
	return art.atlas_frame(model, index, actor_context(index))

func sprite_for(vehicle_id: int):
	if not sprites.has(vehicle_id) and Mobiles.has_id(vehicle_id):
		sprites.merge(build_sprites([vehicle_id]))
		apply_mobile_art()
	return sprites.get(vehicle_id)

func play_mobile_shot(event: Dictionary) -> void:
	var id := int(event.vehicle) if event.has("vehicle") else int(model.actors[event.actor].vehicle)
	# A Dual second volley sounds like a new shot; the teleport beacon has its own.
	var moment: String = "fire" if event.type == "volley" else event.type
	if not Mobiles.has_id(id) or Mobiles.shot_sound_on(id) != moment or not bool(event.get("sound", true)) or bool(event.get("beacon", false)) or event.get("item", "") == "teleport":
		return
	var body = sprite_for(id)
	if body == null:
		return
	if id == 10 and bool(event.get("child",false)):
		var original: AudioStream = body.satellite_sounds[clampi(int(event.weapon),0,2)]
		# The PE names10s3fire.xes, but this XFS build does not contain it.
		if original.get_length() > 0.0:
			sound.play("fire",original)
		return
	sound.play("fire", Mobiles.ShotTiming.stream(id, int(event.weapon), "fire"))

func consume_events() -> void:
	var granted := -1
	for event in model.events:
		art.react(event)
		hud.react(event, model)
		weather_art.react(event, model, sound)
		item_art.react(event, sound)
		match event.type:
			"turn":
				granted = int(event.actor)
				rig.manual = false
				rig.last_impact = Vector2.INF
				aim.charging = false
				cpu.begin_turn()
				player_turn = lan.actions() if lan.battle != null else TurnActions.new(model, model.seat)
				if event.actor == model.seat:
					# HUD.GrantTurn resets the strength bar; the marker keeps the last shot.
					aim.power = 0.0
				sound.play_turn(event.actor == model.seat)
				if lan.battle != null and event.actor == model.seat:
					call_attention()
				if aim.weapon == Match.SPECIAL_WEAPON and not model.can_use_special(model.seat):
					aim.weapon = 0
			"fire":
				rig.manual = false
				play_mobile_shot(event)
			"volley":
				play_mobile_shot(event)
			"projectile_launch":
				play_mobile_shot(event)
			"trico_ss_start":
				rig.last_impact = event.position
				effects.append({"pos":event.position,"radius":0.0,"weapon":2,"vehicle":5,"ss_state":"trico_start","age":0.0,"angle":0.0})
			"jewel_removed":
				if bool(event.get("sound",not bool(event.get("drop",false)))):
					sound.play("explosion",ClientAudio.native_stream("jblast.xes"))
				if bool(event.get("effect",false)):
					effects.append({"jewel":true,"kind":int(event.kind),"pos":event.position,"age":0.0})
			"jewel_score":
				floating.append({"pos":event.position-Vector2(0,35),"text":"%+d" % int(event.delta),"age":0.0,"color":Color("fff3a0")})
			"explosion":
				rig.last_impact = event.position
				var vehicle_id := int(event.get("vehicle", Mobiles.DEFAULT_ID))
				var effect := {"pos": event.position, "radius": event.radius, "weapon": event.weapon, "vehicle": vehicle_id, "child":bool(event.get("child",false)), "raon_mine":bool(event.get("raon_mine",false)), "ss_state":str(event.get("ss_state","normal")), "age": 0.0, "angle":float(event.get("angle",0.0))}
				if vehicle_id == 6:
					effect.primary_angle = impact_rng.randi_range(0,359)
					if int(event.weapon) == 2 and str(effect.ss_state) == "cnormal":
						effect.secondary_angle = impact_rng.randi_range(0,359)
				effects.append(effect)
				if options.screen_shake:
					shake = 7.0
				var original: AudioStream = null
				var body = sprite_for(vehicle_id)
				if body != null:
					original = Mobiles.ShotTiming.stream(vehicle_id, int(event.weapon), "blast")
				sound.play("explosion", original)
			"item":
				# ADR-168 (adaptation): the CPU has no item bar on screen, so its
				# item use is named above the mobile.
				if int(event.actor) != model.seat and Items.has_id(str(event.item)):
					var label: String = Items.definition(str(event.item)).name
					if int(event.get("amount", 0)) != 0:
						label += " %+d" % int(event.amount)
					floating.append({"pos": Vector2(event.position) - Vector2(0, 70), "text": label, "age": 0.0, "color": Items.color(str(event.item)).lightened(0.45)})
			"fall":
				floating.append({"pos": Vector2(model.actors[event.actor].pos.x, minf(float(model.actors[event.actor].pos.y), model.terrain.world_size().y) - 80.0), "text": "QUEDA!", "age": 0.0, "color": Color("ffbc79")})
			"left":
				floating.append({"pos": Vector2(event.position) - Vector2(0, 80), "text": I18n.text("SAIU"), "age": 0.0, "color": Color("ffbc79")})
			"finished":
				# A stale finish cannot award a live rematch. Repeated delivery
				# must keep the original points on screen. Failed saves can retry.
				if model.phase != Match.PHASE_FINISHED or reward > 0:
					continue
				aim.charging = false
				gold_reward = model.player_gold_reward()
				reward = profile.award(model.session_id, model.won(model.seat), model.winner == -1, gold_reward, model.difficulty)
				result_wait = 1.7
				lan.match_finished()
				sound.play("result")
	model.events.clear()
	# HUD.GrantTurn after the turn events: drop the used item, run a queued one.
	if granted >= 0 and screen == "match":
		item_bar.on_turn(self, granted)

func update_hud() -> void:
	if screen != "match":
		return
	var limits: Vector2 = model.aim_limits(model.seat, aim.weapon)
	aim.angle = clampf(aim.angle, limits.x, limits.y)
	var enabled := player_can_act()
	pass_button.disabled = not enabled
	flip_button.disabled = not enabled
	move_left.disabled = not enabled
	move_right.disabled = not enabled
	fire_button.disabled = not enabled
	item_bar.sync(self)
	for index in range(weapon_buttons.size()):
		var button: TextureButton = weapon_buttons[index]
		button.disabled = index == Match.SPECIAL_WEAPON and not model.can_use_special(model.seat)
		if bool(button.get_meta("activated")) != (index == aim.weapon):
			hud.style_button(button, index == aim.weapon)
	weapon_buttons[Match.SPECIAL_WEAPON].tooltip_text = I18n.text("%s: liberado no primeiro turno; depois do uso, volta em quatro turnos próprios.") % I18n.text(model.weapon_rules(model.seat, Match.SPECIAL_WEAPON).name)
	var ss_left := int(model.actors[model.seat].get("ss_lock", 0))
	ss_count.text = str(ss_left) if options.hud_plus and ss_left > 0 else ""
	var displayed_weapon: int = aim.weapon if model.active == model.seat else cpu.weapon()
	if model.phase == Match.PHASE_FINISHED:
		queue_entries = []
	elif model.phase == Match.PHASE_AIM and model.active != model.seat and cpu.plan.is_empty():
		queue_entries = current_order()
	else:
		queue_entries = model.initiative_preview(displayed_weapon)

## Turn order by current readiness only, while the CPU has not chosen a weapon.
## The rule (tie favours the other side) lives in TurnTable.current_order.
func current_order() -> Array:
	return model.current_order()

## State the HUD draws from; HudArt never reads game.gd internals directly.
func hud_state() -> Dictionary:
	return {"power": aim.power, "angle": hud.hud_angle(model, aim.angle, aim.weapon, model.seat),
		"movement": model.movement_left / maxf(1.0, model.movement_budget()), "gold": maxi(0,int(model.actors[model.seat].gold_state.gold)), "queue": queue_entries,
		"drag": options.drag_aiming(), "moving": model.phase==Match.PHASE_AIM and model.active==model.seat and (move_left.is_pressed() or move_right.is_pressed() or Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_RIGHT)),
		"player_name": profile.nickname, "names": lan.names(), "actor_ranks": lan.ranks() if lan.battle != null else [profile.rank, ClassicRanks.CHICK], "weapon": aim.weapon, "aim": aim.angle, "paused_cpu": false, "plus": options.hud_plus}

func _tick_loading(delta: float) -> void:
	loading_elapsed += delta
	if menu != null and is_instance_valid(menu.figures):
		menu.figures.queue_redraw()
	if loading_view != null and is_instance_valid(loading_view):
		loading_view.progress = clampf(loading_elapsed / MatchLoading.HOLD, 0.0, 1.0)
		loading_view.queue_redraw()
	if loading_elapsed < MatchLoading.HOLD:
		return
	start_match()

func _unhandled_key_input(event: InputEvent) -> void:
	if android_enabled() and (effective_paused() or get_viewport().gui_get_focus_owner() is LineEdit):return
	if not event is InputEventKey or event.echo:
		return
	if event.pressed and event.physical_keycode == KEY_F11:
		toggle_fullscreen()
		return
	if screen == "shop" or screen == "loading":
		return
	if event.pressed and event.physical_keycode == KEY_ESCAPE:
		if overlays.kind == "settings":
			close_overlay()
		elif overlays.kind == "options":
			cancel_options()
		elif overlays.kind == "items":
			accept_items()
		elif overlays.is_open():
			if overlays.kind != "result":
				close_overlay()
		elif screen == "menu" and menu != null and menu.popup_open():
			menu.cancel_popup()
		elif screen == "menu":
			show_lobby()
		elif screen == "match":
			show_options()
		return
	if overlays.kind=="settings" or (screen == "menu" and menu != null and menu.popup_open()):
		return
	if event.pressed and event.physical_keycode == KEY_P and screen == "match" and overlays.kind in ["", "options"]:
		show_pause()
		return
	if event.pressed and event.physical_keycode == KEY_H:
		show_help()
		return
	# F1–F6 press the item buttons (extra; also queues on the other turn).
	if event.pressed and screen == "match" and not overlays.is_open() and event.physical_keycode >= KEY_F1 and event.physical_keycode <= KEY_F6:
		item_bar.key(self, event.physical_keycode - KEY_F1)
		return
	if not player_can_act():
		return
	if event.physical_keycode == KEY_SPACE:
		if event.pressed:
			begin_charge()
		else:
			release_charge()
	elif event.pressed:
		match event.physical_keycode:
			KEY_TAB: cycle_weapon()
			KEY_F8: pass_turn()
			KEY_1: select_weapon(0)
			KEY_2: select_weapon(1)
			KEY_3: select_weapon(2)
			KEY_F: flip()

func close_overlay() -> void:
	overlays.close()

func show_help() -> void:
	overlays.show_help(self)

func show_lobby_settings() -> void:
	overlays.show_settings(self)

func show_options() -> void:
	overlays.show_options(self)

## Mobiles whose body the current screen draws; the two room figures may be
## the Random card, which has its own sprite.
func shown_mobiles() -> Array:
	match screen:
		"match":
			return model.actors.map(func(actor): return int(actor.vehicle))
		"loading":
			return loading_config.participants.map(func(pilot): return int(pilot.vehicle))
		"menu":
			if lan.in_room():
				return lan.vehicles()
			return [RoomChoice.RANDOM if player_random else vehicle, RoomChoice.RANDOM if cpu_random else resolved_cpu_id()]
	return []

## The optional redesign follows the saved choice (ADR-HD-BETA). Its sheets are
## large: only the mobiles on screen hold the body, only the ones in the battle
## hold every pose, shots and explosions; the other screens draw the idle strip.
## Everything the screens draw follows the same choice (ADR-170). The art objects
## keep their textures, so a change rebuilds them; a battle keeps what it opened
## with. Controls already on screen are rebuilt by refresh_art.
func sync_art() -> void:
	var wanted: bool = options != null and options.new_graphics
	if (Art.enabled == wanted and drawn_new == wanted) or (screen == "match" and model.terrain != null and screen_hud != null):
		return
	Art.enabled = wanted
	drawn_new = wanted
	map_backgrounds.clear()
	jewel_art.glow.clear()
	weather_art.clear_beams()
	hud = HudArt.new()
	jewel_art = JewelArt.new()
	item_art = ItemArt.new()
	item_bar = ItemBar.new(item_art)
	weather_art = WeatherArt.new()
	room_random_sprite = preload("res://scripts/room_random_sprite.gd").new()
	ui = Kit.new() if wanted else UIFactory.new()
	art_stale = screen in ["lobby", "menu"] and root != null

## Rebuilds the open lobby or room once its settings window is gone.
func refresh_art() -> void:
	if not art_stale or not overlays.kind.is_empty() or (menu != null and menu.popup_open()):
		return
	art_stale = false
	if screen == "menu" and lan.in_room():
		lan.show_room()
	elif screen == "menu":
		show_menu()
	elif screen == "lobby":
		show_lobby()

func apply_mobile_art() -> void:
	sync_art()
	var enabled: bool = options != null and options.new_graphics
	var fighting: Array = model.actors.map(func(actor): return int(actor.vehicle)) if screen == "match" else []
	apply_mobile_bodies()
	for id in sprites:
		if sprites[id].has_method("set_beta_shots"):
			# The JD crystal is a sheet of the Raon (draw_mines).
			if id == 7 and 9 in fighting and 7 not in fighting:
				sprites[id].set_beta_shots(enabled, ["crystal.png"])
			else:
				sprites[id].set_beta_shots(enabled and id in fighting)
	var kinds: Array = fighting.map(func(id): return MobileLooks.look(id).kind) if enabled else []
	weather_art.dragon_sparks.set_art(BetaArt.load_sparks(MobileLooks.by_kind("dragon").beta) if "dragon" in kinds else null)
	weather_art.lightning_beam_art.set_art(BetaArt.load_effects(MobileLooks.by_kind("lightning").beta).get("Lightning.png") if "lightning" in kinds else null)

func apply_mobile_bodies() -> void:
	var shown: Array = shown_mobiles() if options != null and options.new_graphics else []
	for id in sprites:
		if sprites[id].has_method("set_beta"):
			sprites[id].set_beta(id in shown, screen != "match")

func apply_options() -> void:
	apply_mobile_art()
	I18n.set_locale(options.language)
	sound.set_volume(Options.volume_gain(options.sfx))
	sound.set_music_volume(Options.volume_gain(options.bgm))
	queue_redraw()

	if options.fullscreen != window_fullscreen:
		window_fullscreen = options.fullscreen
		WindowMode.apply(get_window(), window_fullscreen)

## F11. An open settings window keeps its own draft: Cancel undoes it there.
func toggle_fullscreen() -> void:
	if android_enabled():
		return
	var panel = overlays.settings_popup if overlays.kind == "settings" else (menu.settings_popup if screen == "menu" and menu != null and menu.popup_open() else null)
	if panel != null:
		panel.extras.fullscreen.button_pressed = not panel.extras.fullscreen.button_pressed
		return
	# The system may have changed the window by itself: start from what is shown.
	window_fullscreen = not (WindowMode.is_fullscreen(get_window()) if WindowMode.supported() else window_fullscreen)
	options.save_value("fullscreen", window_fullscreen)
	WindowMode.apply(get_window(), window_fullscreen)

func save_front_settings(nickname: String) -> bool:
	var previous: String = profile.nickname
	profile.nickname = profile.clean_nickname(nickname) if account_id.is_empty() else account_id
	if not profile.save_profile():
		profile.nickname = previous
		return false
	if not options.save_options():
		profile.nickname = previous
		profile.save_profile()
		return false
	if menu!=null:
		menu.nickname_input.text = profile.nickname
	return true

func accept_options() -> void:
	if overlays.options_popup != null:
		overlays.options_popup.commit()
	options.save_options()
	close_overlay()

func cancel_options() -> void:
	close_overlay()

func quit_battle_options() -> void:
	cancel_options()
	if lan.battle != null:
		show_lobby()
	else:
		show_menu()

## A sala grava a carga no painel direito. Não abre o modal Select Item.
func show_items() -> void:
	pass

func items_label() -> String:
	return I18n.text("Itens (%d/6)") % Items.used_slots(options.items)

func commit_items(next: Array) -> void:
	options.items = Items.sanitize(next)
	options.save_options()
	if menu != null:
		menu.show_loadout(options.items)

## ESC ainda grava se um modal de itens antigo estiver aberto.
func accept_items() -> void:
	commit_items(options.items)
	close_overlay()

func show_pause() -> void:
	overlays.show_pause(self)

func show_result() -> void:
	overlays.show_result(self)

## Com os gráficos novos, o cenário dos menus chega à borda da janela larga.
func fills_window() -> bool:
	return screen in Scenery.SCREENS and Scenery.available()

func visible_rect() -> Rect2:
	return transform.affine_inverse() * get_viewport_rect()

## No computador o palco é 16:10 com faixas pretas. Os menus novos usam a
## janela inteira; a batalha e o visual clássico continuam como eram.
func fit_front() -> void:
	if android_enabled() or screen == "shop":
		return
	var window := get_window()
	var wide := Scenery.wide(Vector2(window.size)) and fills_window()
	var aspect := Window.CONTENT_SCALE_ASPECT_EXPAND if wide else Window.CONTENT_SCALE_ASPECT_KEEP
	if window.content_scale_aspect != aspect:
		window.content_scale_aspect = aspect
	var area := get_viewport_rect()
	var placed := PlatformLayout.fit(area.size, area, Vector2(1280, 800)) if wide else Transform2D.IDENTITY
	if transform != placed:
		transform = placed

## Margins beside the 800×600 stage. The stage itself draws the classic art.
func _draw_classic_front() -> void:
	var origin_x := (1280.0 - 800.0 * 4.0 / 3.0) * 0.5
	var stage_right := origin_x + 800.0 * 4.0 / 3.0
	if Scenery.draw(self, Vector2(origin_x, 0), 4.0 / 3.0, visible_rect()):
		return
	draw_rect(Rect2(0, 0, origin_x, 800), Color("6a8dac"))
	draw_rect(Rect2(stage_right, 0, 1280.0 - stage_right, 800), Color("4a446a"))

## Dois mobiles da sala, no nó que fica acima do fundo e atrás dos botões.
## O piloto usa o equipamento do perfil. A CPU fica com o piloto padrão.
func draw_room_figures(canvas: Node2D) -> void:
	if menu == null:
		return
	var shown := shown_mobiles()
	if shown.is_empty():
		return
	var network: bool = lan.in_room()
	var equipment: Array
	if network:
		pass
	elif screen == "loading":
		var pilots: Array = loading_config.participants
		equipment = [pilots[0].equipment, pilots[1].equipment]
	else:
		equipment = [profile.equipped_set(), profile.catalog.defaults(0)]
	prepare_sprites(shown)
	# A choice made in the room reaches here through the redraw.
	apply_mobile_bodies()
	# The Grub hull light (tank13l) is part of the mobile, here as in the battle;
	# opening it on this canvas clears the previous redraw.
	for sprite in sprites.values():
		if sprite.has_method("begin_hull_glow"):
			sprite.begin_hull_glow(canvas)
	if network:
		for seat in menu.anchors():
			draw_figure(canvas, int(seat.pilot.vehicle), seat.at, seat.facing, seat.pilot.equipment)
		return
	draw_figure(canvas, shown[0], menu.player_anchor, 1, equipment[0])
	# Same default rider as battle: native room draws avatar before chassis
	# (0x4d90c0). Empty equipment would select the legacy foreground rider.
	draw_figure(canvas, shown[1], menu.cpu_anchor, -1, equipment[1])

func _draw_screen_hud() -> void:
	if screen == "match" and is_instance_valid(screen_hud) and model.terrain != null:
		hud.draw_screen(screen_hud,model,hud_state())

func _draw() -> void:
	if is_instance_valid(screen_hud):
		screen_hud.queue_redraw()
	if screen == "shop":
		draw_rect(Rect2(0,0,1280,800),Color("11223c"))
		return
	if screen in ["lobby","menu","loading"]:
		_draw_classic_front()
		return
	if background == null:
		return
	var backdrop: Dictionary = map_background(model.map_id) if model.terrain != null else {}
	if screen == "match" and not options.background:
		# PopupGameOptions "Background: Off" hides the map backdrop.
		draw_rect(Rect2(0, 0, 1280, 800), Color.BLACK)
	elif backdrop.is_empty():
		draw_texture_rect(background, Rect2(0, 0, 1280, 800), false)
	else:
		draw_texture_rect_region(backdrop.texture, Rect2(0, 0, 1280, 800), background_region(backdrop))
		map_art.draw(self,Maps.get_map(model.map_id),background_region(backdrop),elapsed)
	if model.terrain == null:
		return
	var offset := (HudArt.Layout.WORLD.position + Vector2(sin(elapsed * 81.0), cos(elapsed * 74.0)) * shake - rig.position).round()
	draw_set_transform(offset)
	if not model.terrain.map_id.is_empty():
		# Original map: client foreground carries its own crater and blackmask pixels.
		if model.terrain.visual_texture != null:
			draw_texture_rect(model.terrain.visual_texture, model.terrain.visual_rect, false)
	else:
		draw_procedural_terrain()
	# Weather layers draw in world space with their own offset (identity canvas).
	draw_set_transform(Vector2.ZERO)
	# 0x4c3020 darkens the map and columns before riders, shots and HUD.
	var shade := float(art.ss_shade_alpha) / 255.0
	weather_art.draw_columns(self, model, offset, 1.0 - shade)
	if shade > 0.0:
		draw_rect(Rect2(0, 0, 1280, 800), Color(0, 0, 0, shade))
	weather_art.draw_thor(self, model, offset)
	if model.mode == "jewel":
		jewel_art.draw(self,model.jewel_state.get("entities",[]),offset)
		jewel_art.draw_lights(self,model.jewel_state.get("entities",[]),offset)
	else:
		jewel_art.glow.clear()
	for sprite in sprites.values():
		if sprite.has_method("begin_satellites"):
			sprite.begin_satellites(self)
	for satellite in model.satellites.values():
		var satellite_sprite = sprite_for(15 if str(satellite.get("kind","")) == "knight" else 10)
		if satellite_sprite != null:
			satellite_sprite.draw_satellite(self,satellite,offset,clampf(float(model.accumulator)/0.05,0,1))
	draw_set_transform(offset)
	for sprite in sprites.values():
		if sprite.has_method("begin_hull_glow"):
			sprite.begin_hull_glow(self)
	for index in range(model.actors.size()):
		if bool(model.actors[index].get("jewel_waiting",false)):
			continue
		art.draw_actor(self, model, index, offset, actor_context(index))
		if art.motion[index].pose == "using_item":
			var body = sprite_for(int(model.actors[index].vehicle))
			if body != null:
				item_art.draw_using(self, body, art.motion[index], int(model.actors[index].facing), offset)
	hud.draw_world(self, model, offset, hud_state())
	draw_projectiles(offset)
	draw_mines(offset)
	draw_set_transform(Vector2.ZERO)
	weather_art.draw_shell_marks(self, model, offset)
	weather_art.draw_beams(self, offset)
	weather_art.draw_particles(self, offset)
	draw_set_transform(offset)
	for effect in effects:
		if bool(effect.get("jewel",false)):
			jewel_art.draw_effects(self,[effect],offset)
			continue
		var body = sprite_for(int(effect.get("vehicle", -1)))
		if body != null:
			body.draw_effect(self, effect, offset)
	item_art.draw_flames(self, offset)
	draw_floating(offset)
	draw_set_transform(Vector2.ZERO)
	draw_offscreen_markers()

## A shell with the native afterimage history keeps draining after it leaves
## the model; the copy is presentation only and never reaches collision.
func collect_lingering(shells_before: Array) -> void:
	for shell in shells_before:
		if not bool(shell.get("launched", false)) or model.projectiles.any(func(live): return is_same(live, shell)):
			continue
		var body = sprite_for(int(shell.get("vehicle", -1)))
		if body != null and body.has_method("leaves_trail") and body.leaves_trail(shell):
			lingering.append({"shell": shell.duplicate(true), "vehicle": int(shell.vehicle), "age": 0.0})

## Shells in flight, in world space. Each shell keeps its weapon (Dual+ mixes
## S1 and S2 in one turn); the beacon has its own art.
func draw_projectiles(offset: Vector2) -> void:
	for sprite in sprites.values():
		if sprite.has_method("begin_projectiles"):
			sprite.begin_projectiles(self)
	for ghost in lingering:
		var ghost_body = sprite_for(int(ghost.vehicle))
		if ghost_body != null:
			ghost_body.draw_lingering(self, ghost, offset)
	draw_set_transform(offset)
	for source_projectile in model.projectiles:
		var projectile: Dictionary = source_projectile.duplicate()
		var blend := clampf(float(model.accumulator)/0.05,0.0,1.0)
		projectile.draw_fraction = blend
		projectile.hit_pos = Vector2(projectile.get("previous_hit_pos",projectile.hit_pos)).lerp(projectile.hit_pos,blend)
		projectile.pos = Vector2(projectile.get("previous_draw_pos",projectile.pos)).lerp(projectile.pos,blend)
		if not projectile.launched:
			continue
		if bool(projectile.get("beacon", false)):
			item_art.draw_beacon(self, projectile, offset)
			draw_set_transform(offset)
			continue
		var shooter := int(model.actors[model.shot_actor].vehicle)
		var body = sprite_for(shooter)
		if body == null:
			continue
		var shell_weapon := int(projectile.get("weapon", model.shot_weapon))
		var color: Color = model.weapon_rules(model.shot_actor, shell_weapon).color
		if Mobiles.generic_trail(shooter) and not body.native_animation:
			var trail: Array = projectile.trail
			for index in range(1, trail.size()):
				draw_line(trail[index - 1], trail[index], Color(color, float(index) / trail.size() * 0.6), 2.0, true)
		body.draw_projectile(self, projectile, shell_weapon, offset)
		draw_set_transform(offset)

func draw_mines(offset: Vector2) -> void:
	var marks: Array = model.mines.duplicate()
	for projectile in model.projectiles:
		if bool(projectile.get("crystal_body", false)):
			marks.append({"pos": projectile.get("hit_pos", projectile.pos), "crystal": true})
	for effect in model.battle_effects:
		if str(effect.kind) == "jd_crystal":
			marks.append(effect)
	if marks.is_empty():return
	var body = sprite_for(7)
	if body != null and body.has_method("draw_placed"):
		body.draw_placed(self, marks, model.actors, offset)

## Rising texts ("QUEDA!") that fade over 1.5 s.
func draw_floating(offset: Vector2) -> void:
	draw_set_transform(offset)
	for item in floating:
		var pos: Vector2 = item.pos + Vector2(-22, -70 - float(item.age) * 34.0)
		draw_string_outline(ui.bold, pos, I18n.text(item.text), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, 5, Color(0.05, 0.12, 0.18, 1.0 - float(item.age) / 1.5))
		draw_string(ui.bold, pos, I18n.text(item.text), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(item.color, 1.0 - float(item.age) / 1.5))

func draw_procedural_terrain() -> void:
	draw_texture_rect(model.terrain.texture, Rect2(0, 0, 1280, 800), false)
	# Small vegetation details follow the current collision surface.
	for x in range(48, 1240, 31):
		var y: float = model.terrain.surface_at(x)
		if y > 610.0:
			continue
		draw_line(Vector2(x, y), Vector2(x - 3, y - 7), Color("4b8050"), 2.0, true)
		if x % 3 == 0:
			draw_circle(Vector2(x - 3, y - 8), 2.2, Color("f4d5b2"))

func draw_offscreen_markers() -> void:
	# Edge arrows for actors the camera does not show, so the target is never lost.
	var view := HudArt.Layout.WORLD
	for index in range(model.actors.size()):
		var actor: Dictionary = model.actors[index]
		var screen_pos: Vector2 = Vector2(actor.pos) - rig.position + view.position
		if int(actor.hp) <= 0 or view.grow(-10).has_point(screen_pos):
			continue
		var edge := Vector2(clampf(screen_pos.x, 34.0, VIEW_SIZE.x - 34.0), clampf(screen_pos.y, view.position.y + 34.0, view.end.y - 30.0))
		var direction := (screen_pos - edge).normalized()
		if direction == Vector2.ZERO:
			continue
		var tint: Color = Match.VEHICLES[actor.vehicle].color
		var tip := edge + direction * 16.0
		var side := direction.orthogonal() * 10.0
		draw_colored_polygon(PackedVector2Array([tip, edge - side, edge + side]), tint)
		draw_polyline(PackedVector2Array([tip, edge - side, edge + side, tip]), ui.INK, 2.0, true)
		var label := "%s · %dm" % [HudArt.pilot_name(hud_state(), index), int(screen_pos.distance_to(edge) / 10.0)]
		var width: float = ui.bold.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var text_pos := edge - direction * 22.0 + Vector2(-width * 0.5, 5)
		text_pos.x = clampf(text_pos.x, 8.0, VIEW_SIZE.x - width - 8.0)
		draw_string_outline(ui.bold, text_pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, ui.INK)
		draw_string(ui.bold, text_pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, tint.lightened(0.25))

func map_background(id: String) -> Dictionary:
	# Client background (mos.img frame 1); source = the whole original raster.
	if id.is_empty():
		return {}
	if not map_backgrounds.has(id):
		var path := Maps.path(Maps.get_map(id), "background")
		var entry := {}
		if ResourceLoader.exists(path):
			var original := Art.texture(path)
			entry = {"texture": original, "source": Rect2(Vector2.ZERO, original.get_size()), "density": 1.0}
		map_backgrounds[id] = entry
	return map_backgrounds[id]

func background_region(backdrop: Dictionary) -> Rect2:
	# LevelScene parallax: the 1.6:1 window slides across the background as the
	# camera crosses its range, limited to the pixels the file covers.
	var source: Rect2 = backdrop.source
	var window := Vector2(source.size.x, source.size.x / 1.6)
	if window.y > source.size.y:
		window = Vector2(source.size.y * 1.6, source.size.y)
	var limits := camera_limits()
	var fraction := Vector2.ZERO
	if limits.size.x > 0.0:
		fraction.x = (rig.position.x - limits.position.x) / limits.size.x
	if limits.size.y > 0.0:
		fraction.y = (rig.position.y - limits.position.y) / limits.size.y
	var top_left := source.position + (source.size - window) * fraction
	return Rect2((top_left - source.position) * float(backdrop.density), window * float(backdrop.density))

func camera_limits() -> Rect2:
	return rig.limits(model.terrain if model != null else null)

func clamp_camera(value: Vector2) -> Vector2:
	return rig.fit(model.terrain if model != null else null, value)

func camera_goal() -> Vector2:
	return rig.goal(model)

func update_camera(delta: float) -> void:
	rig.update(delta, model)

## Drag aiming sees the motion and the release before the HUD, so letting go
## over the action bar (or a lost release) still ends the drag.
func _input(event: InputEvent) -> void:
	if android_enabled() and screen=="match":
		if event is InputEventMouse and event.device==InputEvent.DEVICE_ID_EMULATION and (touch_mouse_consumed or (not overlays.is_open() and not lifecycle.is_blocked())):
			get_viewport().set_input_as_handled()
			return
		if event is InputEventScreenTouch or event is InputEventScreenDrag:
			if event is InputEventScreenTouch and event.pressed:touch_mouse_consumed=false
			if touch.owners.has(event.index) or (event is InputEventScreenTouch and event.pressed):
				if touch.handle(event,touch_context()):
					touch_mouse_consumed=true
					apply_touch_commands()
					get_viewport().set_input_as_handled()
			return
	if not (aim.charging and aim.drag_aiming):
		return
	if event is InputEventMouseMotion:
		if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			release_drag()
		else:
			update_drag(event.position.x, event.relative.x)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		release_drag()

func _unhandled_input(event: InputEvent) -> void:
	if android_enabled() and (event is InputEventScreenTouch or event is InputEventScreenDrag or (event is InputEventMouse and event.device==InputEvent.DEVICE_ID_EMULATION)):return
	if screen != "match" or overlays.is_open():
		return
	if not paused and model.mode == "jewel" and bool(model.actors[model.seat].get("jewel_waiting",false)):
		var point := Vector2.INF
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			point = event.position
		elif event is InputEventScreenTouch and event.pressed:
			point = event.position
		if point != Vector2.INF and choose_respawn_at(point):
			dragging = false
			return
	# Drag mode: a left press in the world during the player's aim starts the shot.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and options.drag_aiming() and player_can_act() and HudArt.Layout.in_world(event.position,model.mode):
		begin_drag(event.position.x)
		dragging = false
		return
	# Drag the world (mouse or touch) to look around; tracking resumes next turn or shot.
	if camera_limits().size == Vector2.ZERO:
		return
	# Touch is emulated as mouse by default; handle only one source to avoid double panning.
	var touch_as_mouse: bool = ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch", true)
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		# The right (or middle) button always looks around; Drag mode needs it.
		dragging = event.pressed and HudArt.Layout.in_world(event.position,model.mode)
		pan_mask = {MOUSE_BUTTON_LEFT: MOUSE_BUTTON_MASK_LEFT, MOUSE_BUTTON_RIGHT: MOUSE_BUTTON_MASK_RIGHT, MOUSE_BUTTON_MIDDLE: MOUSE_BUTTON_MASK_MIDDLE}[event.button_index]
	elif event is InputEventScreenTouch and not touch_as_mouse:
		dragging = event.pressed and HudArt.Layout.in_world(event.position,model.mode)
	elif event is InputEventMouseMotion and dragging:
		# A release consumed by the HUD must not leave the drag stuck on.
		if not (event.button_mask & pan_mask):
			dragging = false
			return
		rig.manual = true
		rig.position = clamp_camera(rig.position - event.relative * options.scroll_factor())
	elif event is InputEventScreenDrag and dragging and not touch_as_mouse:
		rig.manual = true
		rig.position = clamp_camera(rig.position - event.relative * options.scroll_factor())

func draw_figure(canvas: Node2D, kind: int, pos: Vector2, facing: int, equipment: Dictionary) -> void:
	var body = room_random_sprite if kind==RoomChoice.RANDOM else sprite_for(kind)
	if body == null:
		return
	var context := {}
	if not equipment.is_empty():
		context = {"equipment": equipment, "age": elapsed}
	var shot_facing := facing * int(MobileLooks.look(kind).get("room_facing", 1))
	body.draw(canvas, SpritePose.new(pos.round(), MenuScreen.MOBILE_WIDTH, shot_facing, {
		"frame": body.frame_index("idle", elapsed, 0, false),
		"age": elapsed,
		"avatar_context": context,
	}))

## Android platform adaptation: keep all rules in their existing model methods.
func effective_paused() -> bool:
	return paused or lifecycle.is_blocked()

func cancel_platform_input(reason: String) -> void:
	touch.cancel_all(reason)
	touch.drain_commands()
	touch_move=0
	touch_aim=0
	aim.charging=false
	dragging=false
	touch_selector=""

func fit_platform() -> void:
	if not android_enabled():return
	cancel_platform_input("resize")
	var viewport_size := get_viewport_rect().size
	var safe := Rect2(Vector2.ZERO,viewport_size)
	if OS.has_feature("android"):
		var physical := Vector2(DisplayServer.window_get_size())
		var area := Rect2(DisplayServer.get_display_safe_area())
		if physical.x>0 and physical.y>0:
			area=PlatformLayout.safe_window(area,Rect2(Vector2(DisplayServer.window_get_position()),physical),Vector2(DisplayServer.screen_get_size()),keyboard_height)
			safe=PlatformLayout.safe_canvas(area,get_viewport().get_screen_transform())
			platform_pixels_per_dp=PlatformLayout.dp_scale(get_viewport().get_screen_transform(),DisplayServer.screen_get_dpi())
	platform_safe=safe
	presentation=PlatformLayout.fit(viewport_size,safe,Vector2(1280,800))
	transform=presentation
	if not is_instance_valid(platform_matte):
		platform_matte=Node2D.new()
		platform_matte.z_index=1
		add_child(platform_matte)
		platform_matte.draw.connect(func():
			if screen=="shop":return
			if fills_window():return
			for box in [Rect2(-32768,-32768,32768,65536),Rect2(1280,-32768,32768,65536),Rect2(0,-32768,1280,32768),Rect2(0,800,1280,32768)]:
				platform_matte.draw_rect(box,Color("0b1624"))
		)
	platform_matte.queue_redraw()
	if is_instance_valid(touch_layer):touch_layer.queue_redraw()

func touch_regions() -> Dictionary:
	var dp := Rect2(platform_safe.position/platform_pixels_per_dp,platform_safe.size/platform_pixels_per_dp)
	var regions := TouchControls.regions(dp,model.mode)
	if touch_selector!="":regions.merge(TouchControls.selection(dp,touch_selector))
	var result := {}
	for key in regions:result[key]=Rect2(regions[key].position*platform_pixels_per_dp,regions[key].size*platform_pixels_per_dp)
	return result

func choose_respawn_at(point: Vector2) -> bool:
	if not HudArt.Layout.in_world(point, model.mode):
		return false
	# Consume the world click even if a return point was already selected.
	player_turn.choose_respawn(point.x - HudArt.Layout.WORLD.position.x + rig.position.x)
	return true

func touch_context() -> Dictionary:
	var world := HudArt.Layout.WORLD
	return {"can_act":player_can_act(),"overlay":effective_paused() or overlays.is_open() or get_viewport().gui_get_focus_owner() is LineEdit,
		"waiting":model.mode=="jewel" and bool(model.actors[model.seat].get("jewel_waiting",false)),
		"drag_mode":options.drag_aiming(),"camera_mode":camera_mode,"regions":touch_regions(),
		"world_rect":Rect2(presentation*world.position,world.size*presentation.x.length()),
		"blocked_rects":[Rect2(presentation*HudArt.Layout.JEWEL_PANEL.position,HudArt.Layout.JEWEL_PANEL.size*presentation.x.length())] if model.mode=="jewel" else [],
		"pixels_per_dp":platform_pixels_per_dp}

func build_touch_controls() -> void:
	touch_turn=model.total_turns
	for button in [move_left,move_right,flip_button,fire_button]:button.hide()
	touch_layer=Node2D.new()
	touch_layer.z_index=5
	root.add_child(touch_layer)
	touch_layer.draw.connect(func():
		for key in touch_regions():
			var region: Rect2=touch_regions()[key]
			region=Rect2(presentation.affine_inverse()*region.position,region.size/presentation.x.length())
			var disabled: bool = (touch.busy() and key!="pause" and key!="charge") or (camera_mode and key=="charge")
			if key in ["move_left","move_right","aim_down","aim_up","flip","charge","pass"] or key.begins_with("weapon_"):
				disabled=disabled or not player_can_act()
			var selected: bool = (key=="camera" and camera_mode) or key=="weapon_"+str(aim.weapon)
			touch_layer.draw_style_box(ui.box(Color(0.13,0.33,0.43,0.92) if selected else Color(0.04,0.12,0.2,0.88),6,ui.MUTED if disabled else ui.STEEL,1),region)
			var caption: String = {"move_left":"←","move_right":"→","aim_down":"−","aim_up":"+","flip":"F","charge":"●","camera":"CÂMERA ATIVA" if camera_mode else "CÂMERA","weapons":"ARMA","items":"ITEM","pause":"PAUSA","pass":"PASSAR"}.get(key,key.to_upper())
			if key.begins_with("weapon_"):caption=["S1","S2","SS"][int(key.trim_prefix("weapon_"))]
			if key.begins_with("item_"):
				var slot := int(key.trim_prefix("item_"))
				var items: Array=model.actors[model.seat].items
				caption=str(slot+1)+": "+I18n.text(Items.definition(items[slot].id).name) if slot<items.size() and not items[slot].used else "—"
				disabled=disabled or slot>=items.size() or (slot<items.size() and items[slot].used) or item_bar.blocked(self)
			caption=I18n.text(caption)
			if key=="camera":caption=caption.replace(" ","\n")
			var maximum := int((14 if key.begins_with("item_") or key=="camera" else 18)*platform_pixels_per_dp/presentation.x.length())
			var label := TouchControls.caption_layout(ThemeDB.fallback_font,caption,region.size,maximum)
			for line in label.lines:
				touch_layer.draw_string(ThemeDB.fallback_font,region.position+Vector2(5,label.baseline),line,HORIZONTAL_ALIGNMENT_CENTER,region.size.x-10,label.font_size,ui.MUTED if disabled else ui.CREAM)
				label.baseline+=label.line_height
	)

func apply_touch_commands() -> void:
	for command in touch.drain_commands():
		var action: String=command.action
		match action:
			"move":touch_move=int(command.value)
			"aim":touch_aim=int(command.value)
			"charge_begin":touch_move=0;touch_aim=0;begin_charge()
			"charge_end":release_charge()
			"charge_cancel","drag_cancel":aim.charging=false
			"drag_begin":touch_move=0;touch_aim=0;begin_drag(PlatformLayout.to_canvas(Vector2(command.value,0),presentation).x)
			"drag_update":update_drag(PlatformLayout.to_canvas(Vector2(command.value.x,0),presentation).x,command.value.y/presentation.x.length())
			"drag_end":release_drag()
			"flip":flip()
			"pass":pass_turn()
			"pause":show_pause()
			"camera":camera_mode=not camera_mode
			"weapons":touch_selector="" if touch_selector=="weapon" else "weapon"
			"items":touch_selector="" if touch_selector=="item" else "item"
			"pan":rig.manual=true;rig.position=clamp_camera(rig.position-command.value/presentation.x.length()*options.scroll_factor())
			"respawn":
				var point := PlatformLayout.to_canvas(command.value,presentation)
				choose_respawn_at(point)
		if action.begins_with("weapon_"):select_weapon(int(action.trim_prefix("weapon_")));touch_selector=""
		if action.begins_with("item_"):item_bar.press(self,int(action.trim_prefix("item_")));touch_selector=""
	if is_instance_valid(touch_layer):touch_layer.queue_redraw()

func suspend_platform(reason: String) -> void:
	lifecycle.suspend(reason)
	cancel_platform_input(reason)
	# Preserve the existing pure snapshot and request. No model tick can apply
	# its result while blocked, and restarting would consume live RNG again.
	if sound!=null:sound.set_suspended(true)
	if profile!=null:platform_save_failed=not profile.save_profile()
	if options!=null:platform_save_failed=not options.save_options() or platform_save_failed

func resume_platform() -> void:
	lifecycle.resume()
	if is_instance_valid(root) and not is_instance_valid(root.get_node_or_null("PlatformResume")):
		var card := Control.new()
		card.name="PlatformResume"
		card.size=Vector2(1280,800)
		card.mouse_filter=Control.MOUSE_FILTER_STOP
		card.z_index=100
		root.add_child(card)
		var shade := ColorRect.new()
		Scenery.veil(shade, fills_window())
		shade.color=Color(0.01,0.03,0.06,0.8)
		card.add_child(shade)
		ui.button(card,"Retomar",Vector2(440,320),Vector2(400,96),confirm_platform_resume,true)
		if platform_save_failed:ui.label(card,"Não foi possível salvar o progresso.",Vector2(340,440),Vector2(600,60),24,ui.CREAM)

func confirm_platform_resume() -> void:
	lifecycle.confirm_resume()
	if lifecycle.is_blocked():return
	var card := root.get_node_or_null("PlatformResume")
	if card!=null:card.queue_free()
	if sound!=null:sound.set_suspended(false)

func set_focused(value: bool) -> void:
	focused = value
	if lan.battle != null:
		# The key or button release never arrives here: drop the charge, as the pause does.
		if not value:
			aim.charging = false
		show_focus_warning(not value)
		return
	if not value and screen == "match" and model.phase != Match.PHASE_FINISHED and not overlays.is_open():
		overlays.show_focus_pause(self)

## Network room and match: others wait while the player is in another window.
func call_attention() -> void:
	if focused:
		return
	attention_calls += 1
	get_window().request_attention()

## The others keep playing, so a network match only warns (REQ-LAN-5).
func show_focus_warning(away: bool) -> void:
	var old := root.get_node_or_null("FocusWarning")
	if old != null:
		old.name = "OldFocusWarning"
		old.queue_free()
	if away and screen == "match" and model.phase != Match.PHASE_FINISHED:
		network_notice("FocusWarning", "A partida continua. Volte à janela para jogar.", 150.0)

func network_notice(key: String, text: String, y: float) -> void:
	var card: Panel = ui.panel(root, Vector2(390, y), Vector2(500, 44), ui.INK, 10)
	card.name = key
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line: Label = ui.label(card, text, Vector2(10, 8), Vector2(480, 28), 17, ui.CREAM, true)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _notification(what: int) -> void:
	if not android_enabled():
		# The package smoke runs unattended and may never own the focus.
		if what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_FOCUS_OUT] and not OS.get_cmdline_user_args().has("--ci-smoke"):
			set_focused(what==NOTIFICATION_APPLICATION_FOCUS_IN)
		elif what==NOTIFICATION_WM_CLOSE_REQUEST and screen=="menu":
			remember_room()
		return
	# Focus events reach the game even while the engine has stopped drawing.
	if what==NOTIFICATION_APPLICATION_FOCUS_IN:
		if surface_guard==null:surface_guard=AndroidSurfaceGuard.create()
		if surface_guard!=null:surface_guard.start()
	elif what==NOTIFICATION_APPLICATION_FOCUS_OUT and surface_guard!=null:surface_guard.stop()
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:suspend_platform("background")
	elif what in [NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_APPLICATION_FOCUS_IN]:
		if lifecycle.is_blocked():resume_platform()

func handle_back() -> void:
	if not lifecycle.accept_back(Time.get_ticks_msec()):return
	_handle_platform_back()
	lifecycle.finish_back(Time.get_ticks_msec())

func _handle_platform_back() -> void:
	if lifecycle.is_blocked():
		if not lifecycle.suspended:resume_platform()
		return
	cancel_platform_input("back")
	var exit_dialog := root.get_node_or_null("PlatformExitConfirm")
	if exit_dialog!=null:
		exit_dialog.queue_free()
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit:
		focus.release_focus()
		DisplayServer.virtual_keyboard_hide()
		return
	if overlays.is_open():
		if overlays.kind=="result":show_menu()
		else:close_overlay()
		return
	if screen=="shop":
		if is_instance_valid(shop.modal):shop.close_buy()
		elif shop.attributes_panel.visible:shop.close_attributes()
		else:leave_shop()
	elif screen=="loading":show_menu()
	elif screen=="menu":
		if menu!=null and menu.popup_open():menu.cancel_popup()
		else:show_lobby()
	elif screen=="match":show_pause()
	elif screen=="lobby":
		var dialog := ConfirmationDialog.new()
		dialog.name="PlatformExitConfirm"
		dialog.dialog_text=I18n.text("Sair do Gunbound Recomp?")
		dialog.confirmed.connect(quit_game)
		dialog.canceled.connect(dialog.queue_free)
		root.add_child(dialog)
		dialog.popup_centered()
