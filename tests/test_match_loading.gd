extends "res://tests/support/suite.gd"

const MapChoice = preload("res://scripts/map_choice.gd")
const Loading = preload("res://scripts/match_loading.gd")
const Maps = preload("res://scripts/maps.gd")
const Items = preload("res://scripts/items.gd")
const Choice = preload("res://scripts/room_choice.gd")
const PROFILE := "res://.tools/match-loading/profile.json"

class CountingProfile extends "res://scripts/profile.gd":
	var saves := 0

	func save_profile() -> bool:
		saves += 1
		return super.save_profile()

func run() -> void:
	var x := 148 * Loading.PREVIEW_W / 1800
	check(x == 61 and Loading.column(148, 1800) == x, "Preview column is spawn_x * 748 / map width, truncated")
	check(Loading.column(1673, 1800) == 1673 * 748 / 1800, "Right-side Miramo spawn stays inside the 748 px preview")
	var rows := PackedInt32Array()
	rows.resize(Loading.PREVIEW_W)
	rows.fill(Loading.MASK_H)
	rows[61] = 40
	check(Loading.point(148, 1800, rows) == Vector2(61, 40 + Loading.LABEL_DROP), "Name sits 18 px under the first solid mask pixel")
	check(Loading.point(148, 1800, PackedInt32Array()) == Vector2(61, Loading.EMPTY_MASK_Y), "A missing mask uses the client fallback y=122")
	var catalog_rows := Loading.ground_rows()
	check(catalog_rows.size() == 748 and catalog_rows[61] == 152 and catalog_rows[374] == 128 and catalog_rows[695] == 141, "Miramo mask rows match the extracted load_stage01 scan")
	var rng := RandomNumberGenerator.new()
	var mirror := RandomNumberGenerator.new()
	rng.seed = 42
	mirror.seed = 42
	var map: Dictionary = Maps.get_map(Maps.DEFAULT)
	var rolled: Array = MapChoice.roll_miramo_spawns(rng, map, 1800.0)
	var left: Array = Maps.spawn_points(map, true, 1800.0)
	var right: Array = Maps.spawn_points(map, false, 1800.0)
	var expect_left: Vector2 = left[mirror.randi_range(0, left.size() - 1)]
	var expect_right: Vector2 = right[mirror.randi_range(0, right.size() - 1)]
	check(rolled[0] == expect_left and rolled[1] == expect_right and rng.state == mirror.state, "1×1 spawns use one draw per side, player then CPU")
	check(float(rolled[0].x) < 900.0 and float(rolled[1].x) >= 900.0, "Player spawn stays on the left half and CPU on the right")

	rng.seed = 42
	var resolved := MapChoice.resolve(Maps.DEFAULT, rng)
	check(resolved.spawns == rolled and rng.state == mirror.state, "Room consumes exactly the same two draws")
	check(MapChoice.roll_miramo_spawns(rng, {}, 1800.0).is_empty(), "Missing spawn list fails safely")

	for path in [PROFILE, PROFILE.get_basename() + "-options.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var scene = load("res://scenes/main.tscn").instantiate()
	scene.profile = CountingProfile.new(PROFILE)
	root.add_child(scene)
	scene.set_process(false)
	scene.sound.muted = true
	scene.opening = 0
	scene.show_menu()
	scene.profile.nickname = "Piloto"
	scene.select_vehicle(1)
	scene.select_cpu_vehicle(4)
	scene.start_match()
	check(scene.screen == "match" and int(scene.model.actors[0].vehicle) == 1 and int(scene.model.actors[1].vehicle) == 4, "Direct start_match still enters combat immediately")
	scene.show_menu()
	scene.opening = 0
	scene.select_vehicle(Choice.RANDOM)
	scene.select_cpu_vehicle(4)
	scene.match_seed = 73
	scene.options.items = ["dual"]
	scene.cpu_difficulty = 2
	var saves_before: int = scene.profile.saves
	var before: int = scene.room_rng.state
	var map_before: Texture2D = scene.menu.map_preview.texture
	scene.menu.stage.get_node("Start").pressed.emit()
	check(scene.screen == "loading" and scene.loading_config.participants[0].vehicle in [14, 15] and scene.loading_config.participants[1].vehicle == 4, "Room Start resolves Random before the match and keeps the CPU pick")
	check(scene.room_rng.state != before, "Random and the two spawn draws happen when the loading screen opens")
	check(scene.menu.map_preview.texture == map_before, "Start preserves the selected map bitmap and its embedded MIRAMO TOWN title")
	check(scene.menu.map_preview.visible and scene.menu.map_preview.position == Vector2(332, 51) and scene.menu.map_preview.size == Vector2(136, 84), "Selected map stays inside the native center window")
	check(scene.menu.stage.get_node_or_null("LoadingMobile") == null, "No mobile name overlays the map title")
	check(not scene.menu.cpu_mobile.visible and not scene.menu.player_mobile.visible, "Slot headers remain free of mobile names while loading")
	var view = scene.menu.stage.get_node("MatchLoading")
	check(view != null and view.get_node("SpawnName0").text == "Piloto" and view.get_node("SpawnName1").text == "CPU", "The map preview labels the player and the CPU")
	var player_spawn := Vector2(scene.loading_config.map.spawns[0])
	var cpu_spawn := Vector2(scene.loading_config.map.spawns[1])
	var player_mark: Vector2 = Loading.point(int(player_spawn.x), scene.loading_config.map.world_width, catalog_rows)
	var cpu_mark: Vector2 = Loading.point(int(cpu_spawn.x), scene.loading_config.map.world_width, catalog_rows)
	var font: Font = load("res://assets/classic/room/settings/room_text.fnt")
	var player_width := font.get_string_size("Piloto", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var view_script = load("res://scripts/loading_view.gd")
	var origin: Vector2 = view_script.STAGE_ORIGIN
	check(is_equal_approx(view.get_node("SpawnName0").position.x, origin.x + player_mark.x - player_width * 0.5), "Player name is centered on the mask column")
	check(is_equal_approx(view.get_node("SpawnName1").position.y, origin.y + cpu_mark.y - 18 + 5), "CPU name uses native map-margin conversion plus five pixels below the surface")
	# Independent fixtures from the XFS mask scan, covering every legal Miramo spawn.
	var spawn_x := [148, 325, 448, 596, 743, 883, 1041, 1192, 1363, 1515, 1673]
	var surfaces := [152, 135, 120, 127, 106, 130, 111, 134, 120, 128, 141]
	for i in 11:
		var probe = view_script.new()
		probe.show_marks(1800, [Vector2(spawn_x[i], 0)], PackedStringArray(["Pilot"]))
		check(probe.get_node("SpawnName0").position.y == origin.y + surfaces[i] + 5, "Name stays five pixels below Miramo surface%d" % i)
		probe.free()
	var rolled_player: int = scene.loading_config.participants[0].vehicle
	var rolled_cpu: int = scene.loading_config.participants[1].vehicle
	# Simulate unrelated writes to room/profile data during the hold.
	var frozen: Dictionary = scene.loading_config
	var equipment: Dictionary = scene.profile.equipped_set().duplicate()
	scene.options.items.clear()
	scene.profile.attributes[0] = 30
	scene.profile.equipped[str(scene.profile.gender)].clear()
	scene.match_seed = 99
	scene.opening = 1
	scene.weather_mode = "all"
	scene.cpu_difficulty = 0
	scene.loading_elapsed = 0.0
	scene._process(4.9)
	check(scene.screen == "loading" and view.progress < 1.0, "The screen stays up until the 5 second minimum")
	scene._process(0.2)
	check(scene.screen == "match", "The match starts once the minimum time has elapsed")
	check(scene.model.active == 0 and scene.model.rng.seed == 73 and scene.model.difficulty == 2,
		"Opening, seed and CPU difficulty come from the frozen room")
	check(scene.actor_avatars[0] == equipment and scene.model.actors[0].attributes == frozen.participants[0].attributes,
		"Profile changes during loading do not change battle equipment or stats")
	check(scene.model.actors[0].items == [{"id":"dual","used":false}] and scene.model.actors[1].items.map(func(item): return item.id) == Array(Items.DEFAULT_LOADOUT),
		"Training inventory frozen at Start (CPU carries the default loadout, ADR-168)")
	check(PackedInt32Array(scene.model.weather.weights) == PackedInt32Array(Maps.native_weather(map)), "Map weather frozen at Start")
	check(scene.profile.saves == saves_before + 1, "Room to loading to match saves the nickname once")
	check(int(scene.model.actors[0].vehicle) == rolled_player and int(scene.model.actors[1].vehicle) == rolled_cpu, "Combat uses the mobiles shown on the loading screen")
	check(is_equal_approx(float(scene.model.actors[0].pos.x), player_spawn.x) and is_equal_approx(float(scene.model.actors[1].pos.x), cpu_spawn.x), "Combat spawns are the points marked on the preview")
	check(scene.player_random and not scene.cpu_random, "Leaving for the match does not clear the room's Random choice")
	scene.show_menu()
	scene.select_map("random")
	scene.select_vehicle(Choice.RANDOM)
	scene.select_cpu_vehicle(Choice.RANDOM)
	for loading in [true, false]:
		scene.room_rng.seed = 82
		mirror.seed = 82
		var expected := {} if loading else MapChoice.resolve("random", mirror)
		var vehicles := [Choice.roll(mirror), Choice.roll(mirror)]
		if loading:
			expected = MapChoice.resolve("random", mirror)
		var config: Dictionary = scene.resolve_training(loading)
		check(config.map == expected and scene.room_rng.state == mirror.state, "Random map and spawns drawn once")
		check([config.participants[0].vehicle, config.participants[1].vehicle] == vehicles, "Direct and loading preserve their draw order")
	scene.free()
	for path in [PROFILE, PROFILE.get_basename() + "-options.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	finish("MATCH LOADING CHECKS")
