extends Node
## Release templates disable --script. Game._ready selects this runtime smoke
## only for --ci-smoke, injecting an isolated profile before any normal setup.
const JewelSmoke = preload("res://scripts/ci/jewel_smoke.gd")
const MapSmoke = preload("res://scripts/ci/map_smoke.gd")
const CombatSmoke = preload("res://scripts/ci/combat_smoke.gd")

var failures := 0
var view
var requested: Dictionary = {}
var cases := {"shots": 0, "maps": 0, "jewel": 0, "ui": 0}

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("PACKAGED SMOKE FAIL: ", message)

func validate_arguments(arguments: PackedStringArray) -> Dictionary:
	var version := ""
	var profile_path := ""
	for index in range(arguments.size() - 1):
		if arguments[index] == "--ci-version":
			version = arguments[index + 1]
		if arguments[index] == "--ci-profile":
			profile_path = arguments[index + 1]
	# The launcher creates this dedicated directory with tempfile. In particular,
	# an absolute path to the real user profile must never qualify as a smoke.
	var isolated := profile_path.is_absolute_path() and profile_path.get_file() == "ci-profile.json"
	isolated = isolated and profile_path.get_base_dir().get_file().begins_with("gunbound-package-")
	return {"ok": not version.is_empty() and isolated, "version": version, "profile": profile_path}

func prepare(target, arguments: PackedStringArray = OS.get_cmdline_user_args()) -> bool:
	if OS.has_feature("android"):
		return false
	requested = validate_arguments(arguments)
	if not requested.ok or str(ProjectSettings.get_setting("application/config/version", "")) != requested.version:
		return false
	view = target
	view.profile = load("res://scripts/profile.gd").new(requested.profile)
	view.options = load("res://scripts/options.gd").new(requested.profile + "-options.json")
	return true

func _ready() -> void:
	call_deferred("run")

func finish_report() -> void:
	pass

func check_media() -> void:
	const Timing = preload("res://scripts/classic_shot_timing.gd")
	Timing.prewarm()
	check(preload("res://scripts/mobile_looks.gd").ids().size() == 16, "mobile roster")
	for id in range(1, 17):
		# Android keeps only the visible pair. Probe one uncached mobile at a time.
		var sprite = view.sprites.get(id)
		if sprite == null:
			sprite = view.build_sprites([id]).get(id)
		check(sprite != null and sprite.texture is Texture2D and not sprite.rider_offsets.is_empty(), "mobile %d" % id)
		if id == 10 and sprite != null:
			check(sprite.satellite_sounds.size() == 3, "ASate audio slots")
			for slot in sprite.satellite_sounds.size():
				check((sprite.satellite_sounds[slot].get_length() > 0) == (slot < 2), "ASate audio %d" % slot)
		for weapon in range(3):
			var row := Timing.shot(id, weapon)
			for role in ["fire", "blast"]:
				var entry: Dictionary = row.get("sounds", {}).get(role, {})
				var stream := Timing.stream(id, weapon, role)
				var present := bool(entry.get("present", false))
				check(entry.has("present") and present == (not str(entry.get("resource", "")).is_empty())
					and stream is AudioStreamWAV and present == (stream.get_length() > 0), "%d/%d %s" % [id, weapon, role])
	print("PACKAGED MEDIA: ", "PASS" if failures == 0 else "FAIL", " (16 mobiles, 48 combinations)")

## New Graphics (beta) on: lobby, room, shop and a battle draw with the new art,
## and turning it off restores the original one (REQ-DS-1/REQ-DS-3).
func check_new_graphics() -> void:
	const Art = preload("res://scripts/design/art.gd")
	var tree: SceneTree = view.get_tree()
	view.show_menu()
	var native: Vector2 = view.hud.textures.values()[0].get_size()
	view.options.new_graphics = true
	view.show_lobby()
	view.apply_mobile_art()
	check(Art.enabled, "new graphics turn on")
	var folders := {}
	for path in Art.assets():
		check(not Art.entry(path).is_empty(), "new art missing: " + path)
		var folder: String = str(path).get_base_dir()
		if not folders.has(folder):
			folders[folder] = true
			check(Art.texture("res://" + path) is CanvasTexture, "new art does not load: " + path)
	check(folders.size() > 20, "new art catalog packaged")
	check(FileAccess.file_exists("res://assets/hd/avatars/xfs/motion.json"), "avatar motion packaged")
	for screen in ["show_lobby", "show_menu", "show_shop"]:
		view.call(screen)
		for _frame in 3:
			await tree.process_frame
	view.show_menu()
	view.select_map("metropolis_a")
	view.set_room_mode("solo")
	view.begin_loading()
	await tree.process_frame
	view._tick_loading(10.0)
	for _frame in 5:
		await tree.process_frame
	check(view.screen == "match" and view.model.terrain.visual.get_width() > view.model.terrain.visual_rect.size.x, "battle draws the new ground")
	check(view.hud.textures.values()[0].get_size() == native, "new HUD keeps the logical size")
	view.show_menu()
	view.options.new_graphics = false
	view.apply_mobile_art()
	view.show_menu()
	check(not Art.enabled, "new graphics turn off")
	print("PACKAGED NEW GRAPHICS: ", "PASS" if failures == 0 else "FAIL")

func run() -> void:
	for forbidden in ["res://override.cfg", "res://export_credentials.cfg", "res://tests/test_runner.gd", "res://.github/workflows/desktop.yml", "res://assets/xfs/reference/avatar.xfs", "res://assets/xfs/reference/mh.dat"]:
		check(not FileAccess.file_exists(forbidden) and not ResourceLoader.exists(forbidden), "unexpected private/source resource: " + forbidden)
	for path in ["res://scenes/main.tscn", "res://scripts/match.gd", "res://assets/hd/pilot_side.png",
			"res://scenes/launcher.tscn", "res://assets/launcher/icon.png", "res://assets/launcher/poster.png"]:
		check(ResourceLoader.exists(path), "missing resource: " + path)
	for path in ["res://assets/xfs/shop/catalog.json", "res://assets/xfs/avatars/catalog.json", "res://assets/classic/manifest.json", "res://assets/xfs/result/catalog.json", "res://assets/xfs/jewel/catalog.json", "res://assets/xfs/jewel/combat.json"]:
		check(FileAccess.file_exists(path), "missing catalog: " + path)
	if failures == 0:
		view.set_process(false)
		view.sound.muted = true
		await get_tree().process_frame
		print("PACKAGED SMOKE: lobby initialized")
		check(view.screen == "lobby", "lobby initialization failed")
		view.show_menu()
		await get_tree().process_frame
		print("PACKAGED SMOKE: room initialized")
		check(view.screen == "menu", "room initialization failed")
		view.show_shop()
		await get_tree().process_frame
		print("PACKAGED SMOKE: shop initialized")
		check(view.screen == "shop", "shop initialization failed")
		check(view.profile.path == requested.profile and view.profile.save_profile(), "temporary profile save failed")
		cases.ui = 3
	if failures == 0:
		check_media()
		var shots := CombatSmoke.run(check)
		cases.shots = shots
		check(shots == 48, "all 16 mobiles and three weapons exercised")
		print("PACKAGED COMBAT: ", "PASS" if failures == 0 else "FAIL", " (", shots, " shots)")
	if failures==0:
		cases.maps = MapSmoke.run(check,false)
		check(cases.maps==66,"all22map sides and three weapons packaged")
		print("PACKAGED MAPS: ","PASS" if failures==0 else "FAIL")
	if failures==0:
		cases.jewel = JewelSmoke.run(check)
		check(cases.jewel==22,"JEWEL objective packaged on all22map sides")
		view.show_menu()
		view.select_map("meta_mine_b")
		view.set_room_mode("jewel")
		view.begin_loading()
		check(view.screen=="loading" and view.loading_config.mode=="jewel","packaged JEWEL loading")
		view._tick_loading(10.0)
		check(view.screen=="match" and view.model.mode=="jewel" and view.model.map_id=="meta_mine_b","packaged JEWEL selector/map/context")
		print("PACKAGED JEWEL: ","PASS" if failures==0 else "FAIL")
	if failures == 0:
		await check_new_graphics()
	view.queue_free()
	await get_tree().process_frame
	print("PACKAGED SMOKE: ", "PASS" if failures == 0 else "FAIL")
	finish_report()
	get_tree().quit(0 if failures == 0 else 1)
