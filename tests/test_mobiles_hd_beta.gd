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
	var playbacks := audio_playbacks(scene.sound)
	scene.free()
	await await_audio_release(playbacks)
