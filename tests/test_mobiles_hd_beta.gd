extends "res://tests/support/suite.gd"
## ADR-HD-BETA: the optional redesign swaps only the body texture and its
## source rectangles. Off is the default and restores the same resources.
const I18n = preload("res://scripts/i18n.gd")
const Options = preload("res://scripts/options.gd")
const BetaArt = preload("res://scripts/mobile_beta_art.gd")
const Looks = preload("res://scripts/mobile_looks.gd")
const FOLDER := "res://.tools/hd-beta"
const BETA_IDS := [2, 14]

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	check_options()
	check_sprites()
	check_shots()
	check_catalog()
	await check_scene()
	finish("MOBILES HD BETA CHECKS")

func clean(path: String) -> String:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return path

func check_options() -> void:
	var path := clean(FOLDER + "/options.json")
	var options = Options.new(path)
	options.load_options()
	check(options.new_graphics == false, "The beta starts off")
	options.new_graphics = true
	check(options.save_options(), "The choice is saved")
	var saved = Options.new(path)
	saved.load_options()
	check(saved.new_graphics == true, "The choice persists")
	for invalid in ['{"version":1,"sfx":40}', '{"version":1,"sfx":40,"new_graphics":"yes"}']:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(invalid)
		file.close()
		var old = Options.new(path)
		old.load_options()
		check(old.new_graphics == false and old.sfx == 40, "Older or invalid preferences keep the beta off")

func check_sprites() -> void:
	var sprites: Dictionary = load("res://scripts/game.gd").build_sprites()
	for id in sprites:
		var sprite = sprites[id]
		if id not in BETA_IDS:
			check(str(Looks.look(id).get("beta", "")).is_empty(), "Mobile %d has no beta art" % id)
			if sprite.has_method("set_beta"):
				var same: Texture2D = sprite.texture
				sprite.set_beta(true)
				check(sprite.texture == same and not sprite.beta, "Mobile %d ignores the beta" % id)
			continue
		var texture: Texture2D = sprite.texture
		var paint: CanvasTexture = sprite.paint_texture
		var density: float = sprite.density
		var geometry := [sprite.cell, sprite.pivot, sprite.contact_y, sprite.hull_width, sprite.rider_offset(30)]
		var rects := []
		for index in [0, 30, 205, 410]:
			var source: Rect2 = sprite.frame_rect(index)
			rects.append(Rect2(source.position / density, source.size / density))
		check(not texture.resource_path.contains("/beta/"), "Mobile %d starts with its current art" % id)
		sprite.set_beta(true)
		check(sprite.beta and sprite.texture.resource_path == str(Looks.look(id).beta) + "/CharacterSpritesheet.png", "Mobile %d switches to the redesign" % id)
		check(sprite.density == BetaArt.DENSITY and sprite.texture.get_size() == texture.get_size() / density * BetaArt.DENSITY, "Mobile %d keeps the native grid" % id)
		check(sprite.paint_texture.diffuse_texture == sprite.texture and sprite.paint_texture.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS and sprite.texture.get_image().has_mipmaps(), "Mobile %d is reduced with mipmaps" % id)
		check(geometry == [sprite.cell, sprite.pivot, sprite.contact_y, sprite.hull_width, sprite.rider_offset(30)], "Mobile %d keeps pivots, contact and rider" % id)
		var step := 0
		for index in [0, 30, 205, 410]:
			var source: Rect2 = sprite.frame_rect(index)
			check(Rect2(source.position / BetaArt.DENSITY, source.size / BetaArt.DENSITY).is_equal_approx(rects[step]), "Mobile %d frame %d samples the same cell" % [id, index])
			step += 1
		sprite.set_beta(false)
		check(not sprite.beta and sprite.texture == texture and sprite.paint_texture == paint and sprite.density == density, "Mobile %d returns to the same original" % id)

func check_shots() -> void:
	var sprites: Dictionary = load("res://scripts/game.gd").build_sprites([2, 5, 14])
	for id in [5, 14]:
		sprites[id].set_beta_shots(true)
		check(sprites[id].beta_shots.is_empty(), "Mobile %d has no new shots yet" % id)
	var sprite = sprites[2]
	var root_folder := str(Looks.look(2).beta)
	var catalog := BetaArt.read_catalog(root_folder)
	var before := {}
	for name in sprite.meta.sheets:
		before[name] = [sprite._optional_cached(name), sprite.sheet_density.get(name, 1.0), sprite.cell_frame(name, 3)]
	check(catalog.sheets.keys().size() == sprite.meta.sheets.size(), "Every Bigfoot shot and explosion has new art")
	sprite.set_beta_shots(true)
	for name in sprite.meta.sheets:
		var art: CanvasTexture = sprite._optional_cached(name)
		check(art.diffuse_texture.resource_path == root_folder + "/" + name and art.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS and art.diffuse_texture.get_image().has_mipmaps(), "%s uses the redesign" % name)
		var frame: Array = sprite.cell_frame(name, 3)
		var old: Rect2 = before[name][2][0]
		check(frame[1] == before[name][2][1] and Rect2(frame[0].position / BetaArt.DENSITY, frame[0].size / BetaArt.DENSITY).is_equal_approx(Rect2(old.position / before[name][1], old.size / before[name][1])), "%s keeps the native cell and origin" % name)
		check(FileAccess.get_sha256(root_folder + "/" + name) == catalog.sheets[name].sha256 and FileAccess.get_sha256(sprite.asset_folder + "/" + name) == catalog.sheets[name].source_sha256, "%s records both sheets" % name)
	sprite.set_beta_shots(false)
	check(before.keys().all(func(name): return sprite._optional_cached(name) == before[name][0] and sprite.sheet_density.get(name, 1.0) == before[name][1]), "Turning it off returns the same shot art")
	for change in [{"scale": 4}, {"size": [1, 1]}, {"source_size": [1, 1]}]:
		var broken: Dictionary = catalog.duplicate(true)
		broken.sheets["Flame1.png"].merge(change, true)
		var loaded := BetaArt.validated_shots(root_folder, broken, "bigfoot", sprite.asset_folder, sprite.meta)
		check(not loaded.has("Flame1.png") and loaded.size() == before.size() - 1, "Another %s keeps only that sheet original" % change.keys()[0])
	var foreign: Dictionary = catalog.duplicate(true)
	foreign.kind = "mage"
	check(BetaArt.validated_shots(root_folder, foreign, "bigfoot", sprite.asset_folder, sprite.meta).is_empty() and BetaArt.validated_shots(root_folder, {}, "bigfoot", sprite.asset_folder, sprite.meta).is_empty(), "A foreign or missing catalog keeps every shot original")

func check_catalog() -> void:
	for id in BETA_IDS:
		var look: Dictionary = Looks.look(id)
		var folder := "res://assets/classic/mobiles/" + str(look.kind)
		var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder + "/frames.json"))
		var native: Texture2D = load(folder + "/CharacterSpritesheet.png")
		var catalog := BetaArt.read_catalog(str(look.beta))
		check(BetaArt.validated(look.beta, catalog, look.kind, folder, meta, native) != null, "%s catalog matches the native sheet" % look.kind)
		check(FileAccess.get_sha256(str(look.beta) + "/CharacterSpritesheet.png") == catalog.sha256 and FileAccess.get_sha256(folder + "/CharacterSpritesheet.png") == catalog.source.sha256, "%s catalog records both sheets" % look.kind)
		for change in [{"kind": "mage"}, {"scale": 4}, {"version": 2}, {"columns": 19}, {"size": [1, 1]}, {"cell": [1, 1]}, {"frames_json": {}}]:
			var broken: Dictionary = catalog.duplicate(true)
			broken.merge(change, true)
			check(BetaArt.validated(look.beta, broken, look.kind, folder, meta, native) == null, "%s refuses a catalog with another %s" % [look.kind, change.keys()[0]])
		check(BetaArt.validated("res://assets/hd/beta/missing", catalog, look.kind, folder, meta, native) == null, "%s without the sheet stays original" % look.kind)
		check(BetaArt.validated(look.beta, {}, look.kind, folder, meta, native) == null, "%s without a catalog stays original" % look.kind)

func check_scene() -> void:
	var path := clean(FOLDER + "/profile.json")
	clean(FOLDER + "/profile-options.json")
	var scene = load("res://scenes/main.tscn").instantiate()
	scene.profile = load("res://scripts/profile.gd").new(path)
	root.add_child(scene)
	scene.set_process(false)
	scene.sound.muted = true
	await process_frame
	check(BETA_IDS.all(func(id): return not scene.sprite_for(id).beta), "A new profile opens with the original art")
	scene.show_lobby_settings()
	await process_frame
	var panel = scene.overlays.settings_popup
	check(panel.new_graphics.button_pressed == false, "The panel shows the beta off")
	check(panel.new_graphics.text == "Novos gráficos (beta)" and I18n.text(panel.new_graphics.text) == "New Graphics (beta)", "One option names every new graphic")
	panel.new_graphics.button_pressed = true
	check(BETA_IDS.all(func(id): return scene.sprite_for(id).beta), "Checking the box previews the redesign")
	scene.sprites.erase(14)
	check(scene.sprite_for(14).beta, "A sprite built later follows the option")
	panel.cancel_button.pressed.emit()
	await process_frame
	check(scene.options.new_graphics == false and BETA_IDS.all(func(id): return not scene.sprite_for(id).beta), "Cancel restores the original art")
	scene.show_lobby_settings()
	await process_frame
	panel = scene.overlays.settings_popup
	panel.new_graphics.button_pressed = true
	panel.accept_button.pressed.emit()
	await process_frame
	var saved = Options.new(scene.options.path)
	saved.load_options()
	check(saved.new_graphics and scene.sprite_for(2).beta, "Save keeps the redesign on for the next launch")
	check(scene.sprite_for(2).beta_shots.is_empty(), "The lobby does not load the new shots")
	scene.vehicle = 2
	scene.cpu_vehicle = 5
	scene.show_menu()
	scene.start_match()
	check(not scene.sprite_for(2).beta_shots.is_empty(), "The battle loads the shots of its mobiles")
	scene.options.new_graphics = false
	scene.apply_options()
	check(scene.sprite_for(2).beta_shots.is_empty(), "The option also turns the shots off during a battle")
	scene.options.new_graphics = true
	scene.apply_options()
	scene.show_menu()
	check(scene.sprite_for(2).beta_shots.is_empty() and scene.sprite_for(2).beta, "Back in the room the shots are released")
	var playbacks := audio_playbacks(scene.sound)
	scene.free()
	await await_audio_release(playbacks)
