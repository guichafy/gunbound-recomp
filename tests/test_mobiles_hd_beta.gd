extends "res://tests/support/suite.gd"
## ADR-HD-BETA: the optional redesign swaps only the body texture and its
## source rectangles. Off is the default and restores the same resources.
const I18n = preload("res://scripts/i18n.gd")
const Options = preload("res://scripts/options.gd")
const BetaArt = preload("res://scripts/mobile_beta_art.gd")
const Looks = preload("res://scripts/mobile_looks.gd")
const FOLDER := "res://.tools/hd-beta"
const BETA_IDS := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16]
# Mobiles whose hull light follows the new body.
const LIGHT_IDS := [3, 13]
# Mobiles whose shots and explosions already have new art, with or without a new body.
const SHOT_IDS := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16]
# Effects drawn by code that also have new art.
const EFFECTS := {1: ["LaserEffect.png"], 8: ["Lightning.png"], 10: ["Ion.png", "LaserEffect.png"], 12: ["WaterEffect.png"], 15: ["Child.png", "ChildLight.png", "Ion.png", "IonLight.png"]}

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	check_options()
	check_sprites()
	check_lights()
	check_idle()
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
		var texture: Texture2D = sprite.texture
		var paint: CanvasTexture = sprite.paint_texture
		var density: float = sprite.density
		var geometry := [sprite.cell, sprite.pivot, sprite.contact_y, sprite.hull_width, sprite.rider_offset(30)]
		var rects := []
		for index in [0, 30, 205, 410]:
			var source: Rect2 = sprite.frame_rect(index)
			rects.append(Rect2(source.position / density, source.size / density))
		check(not texture.resource_path.contains("/beta/"), "Mobile %d starts with its current art" % id)
		check(sprite.hull_width == 60.0, "Mobile %d draws one client pixel per world pixel" % id)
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

## The additive hull light of Nak and Grub covers the same place on the body.
func check_lights() -> void:
	var sprites: Dictionary = load("res://scripts/game.gd").build_sprites(LIGHT_IDS)
	for id in LIGHT_IDS:
		var sprite = sprites[id]
		var native: CanvasTexture = sprite.hull_light
		var folder := "res://assets/classic/mobiles/" + str(Looks.look(id).kind)
		var root_folder := str(Looks.look(id).beta)
		sprite.set_beta_shots(true)
		sprite.set_beta(true)
		sprite.set_beta_shots(false)
		var light: Texture2D = sprite.hull_light.diffuse_texture
		check(light.resource_path == root_folder + "/" + BetaArt.LIGHT and light.get_size() == native.diffuse_texture.get_size() * BetaArt.DENSITY, "Mobile %d brings its hull light with the body" % id)
		check(light.get_image().has_mipmaps(), "Mobile %d hull light is reduced with mipmaps" % id)
		sprite.set_beta(false)
		check(sprite.hull_light == native, "Mobile %d returns to the same hull light" % id)
		var catalog := BetaArt.read_catalog(root_folder)
		check(FileAccess.get_sha256(root_folder + "/" + BetaArt.LIGHT) == catalog.light.sha256 and FileAccess.get_sha256(folder + "/" + BetaArt.LIGHT) == catalog.light.source_sha256, "Mobile %d catalog records both lights" % id)
		check(BetaArt.validated_light(root_folder, catalog, Looks.look(id).kind, folder, sprite.meta) == light, "Mobile %d light matches the catalog" % id)
		for change in [{"scale": 4}, {"cell": [1, 1]}, {"size": [1, 1]}, {"source": "other.png"}]:
			var broken: Dictionary = catalog.duplicate(true)
			broken.light.merge(change, true)
			check(BetaArt.validated_light(root_folder, broken, Looks.look(id).kind, folder, sprite.meta) == null, "Mobile %d refuses a light with another %s" % [id, change.keys()[0]])
	var nak = sprites[3]
	var pose = load("res://scripts/sprite_pose.gd").new(Vector2(100, 100), 70.0, 1, {"frame": 245})
	var before: Dictionary = nak.hull_light_layer(pose)
	nak.set_beta(true)
	var after: Dictionary = nak.hull_light_layer(pose)
	check(after.target == before.target and after.transform == before.transform and after.source == Rect2(before.source.position * BetaArt.DENSITY, before.source.size * BetaArt.DENSITY), "The new light covers the same place")

## The room and the loading draw only the idle, so they load only its frames.
func check_idle() -> void:
	var sprites: Dictionary = load("res://scripts/game.gd").build_sprites(BETA_IDS)
	for id in BETA_IDS:
		var sprite = sprites[id]
		var root_folder := str(Looks.look(id).beta)
		var catalog := BetaArt.read_catalog(root_folder)
		var texture: Texture2D = sprite.texture
		var light = sprite.get("hull_light")
		sprite.set_beta(true, true)
		check(sprite.beta and sprite.texture.resource_path == root_folder + "/Idle.png" and sprite.density == BetaArt.DENSITY, "Mobile %d shows the idle strip" % id)
		check(sprite.paint_texture.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS and sprite.texture.get_image().has_mipmaps(), "Mobile %d strip is reduced with mipmaps" % id)
		var strip: Vector2 = sprite.texture.get_size()
		check(strip.x * strip.y * 6 < float(catalog.size[0]) * float(catalog.size[1]), "Mobile %d strip is a fraction of the sheet" % id)
		var cells := {}
		for step in 140:
			var frame: int = sprite.frame_index("idle", step / 20.0, 0, false)
			cells[frame] = sprite.frame_rect(frame)
			check(frame in Array(sprite.sheet_frames) and Rect2(Vector2.ZERO, strip).encloses(cells[frame]), "Mobile %d frame %d is in the strip" % [id, frame])
		check(cells.values().all(func(rect): return cells.values().count(rect) == 1), "Mobile %d has one cell per idle frame" % id)
		check(catalog.idle.source_sha256 == catalog.sha256 and FileAccess.get_sha256(root_folder + "/Idle.png") == catalog.idle.sha256, "Mobile %d strip comes from the sheet in use" % id)
		if id == 13:
			check(sprite.hull_light.diffuse_texture.resource_path == root_folder + "/IdleLight.png" and sprite.light_density == BetaArt.DENSITY, "The Grub strip brings its light")
			check(catalog.idle.light.source_sha256 == catalog.light.sha256 and FileAccess.get_sha256(root_folder + "/IdleLight.png") == catalog.idle.light.sha256, "The Grub light strip comes from the light in use")
		# One of each: common sprite, own sprite, strip off the first row, own light.
		if id in [2, 3, 5, 13]:
			sprite.set_beta(true)
			check(sprite.texture.resource_path == root_folder + "/CharacterSpritesheet.png" and sprite.sheet_frames.is_empty(), "Mobile %d enters the battle with every pose" % id)
			if id in LIGHT_IDS:
				check(sprite.hull_light.diffuse_texture.resource_path == root_folder + "/" + BetaArt.LIGHT, "Mobile %d enters the battle with its light" % id)
			sprite.set_beta(true, true)
			check(sprite.texture.resource_path == root_folder + "/Idle.png", "Mobile %d goes back to the strip" % id)
		sprite.set_beta(false)
		check(sprite.texture == texture and sprite.get("hull_light") == light and sprite.sheet_frames.is_empty(), "Mobile %d returns from the strip to the same original" % id)
		for change in [{"size": [1, 1]}, {"frames": []}, {"source_sha256": "other"}]:
			var broken: Dictionary = catalog.duplicate(true)
			broken.idle.merge(change, true)
			check(BetaArt.validated_idle(root_folder, broken, Looks.look(id).kind, "res://assets/classic/mobiles/" + str(Looks.look(id).kind)).is_empty(), "Mobile %d refuses a strip with another %s" % [id, change.keys()[0]])

func check_shots() -> void:
	var sprites: Dictionary = load("res://scripts/game.gd").build_sprites(SHOT_IDS)
	for id in SHOT_IDS:
		check_mobile_shots(id, sprites[id])
	# Same client explosion: both mobiles share the art.
	for name in ["Flame1.png", "Flame2.png"]:
		check(FileAccess.get_sha256(str(Looks.look(4).beta) + "/" + name) == FileAccess.get_sha256(str(Looks.look(5).beta) + "/" + name), "Armor and Trico share %s" % name)
	for pair in [[1, 10, "Flame2.png"], [8, 9, "Flame1.png"]]:
		check(FileAccess.get_sha256("res://assets/classic/mobiles/%s/%s" % [Looks.look(pair[0]).kind, pair[2]]) == FileAccess.get_sha256("res://assets/classic/mobiles/%s/%s" % [Looks.look(pair[1]).kind, pair[2]]) and FileAccess.get_sha256(str(Looks.look(pair[0]).beta) + "/" + pair[2]) == FileAccess.get_sha256(str(Looks.look(pair[1]).beta) + "/" + pair[2]), "%s shares its new explosion" % str(pair))
	check_crystal(sprites[7])
	check_sparks()
	check_effects(sprites)

## A JD battle needs only one sheet of the Raon.
func check_crystal(raon) -> void:
	var mine: CanvasTexture = raon._optional_cached("Mine.png")
	var crystal: CanvasTexture = raon._optional_cached("crystal.png")
	raon.set_beta_shots(true, ["crystal.png"])
	check(raon.beta_shots.keys() == ["crystal.png"] and raon._optional_cached("Mine.png") == mine and raon._optional_cached("crystal.png") != crystal, "The JD crystal loads alone")
	raon.set_beta_shots(true)
	check(raon.beta_shots.size() > 1 and raon._optional_cached("Mine.png") != mine, "A battle with the Raon loads the rest")
	raon.set_beta_shots(false)
	check(raon.beta_shots.is_empty() and raon._optional_cached("Mine.png") == mine and raon._optional_cached("crystal.png") == crystal, "Both ways return the client sheets")

## Sheets drawn as shots or explosions. The body sheets are not among them, and
## the game never draws the SSFlame of Armor and JD.
func shot_sheets(kind: String, sprite) -> Array:
	var names: Array = sprite.meta.sheets.keys()
	for body in ["CharacterSpritesheet.png", "CharacterSpritesheetLight.png"]:
		names.erase(body)
	if kind in ["armor", "jd"]:
		names.erase("SSFlame.png")
		for weapon in 3:
			check(sprite.effect_sheets({"weapon": weapon}) == ["Flame%d.png" % (weapon + 1)], "%s shot %d draws only its own explosion" % [kind, weapon])
	return names

func check_mobile_shots(id: int, sprite) -> void:
	var kind := str(Looks.look(id).kind)
	var folder := "res://assets/classic/mobiles/" + kind
	var root_folder := str(Looks.look(id).beta)
	var catalog := BetaArt.read_catalog(root_folder)
	var names := shot_sheets(kind, sprite)
	var before := {}
	for name in names:
		before[name] = [sprite._optional_cached(name), sprite.sheet_density.get(name, 1.0), sprite.cell_frame(name, 3)]
	check(catalog.sheets.keys().size() == names.size() and names.all(func(name): return catalog.sheets.has(name)), "Every %s shot and explosion has new art" % kind)
	var capacity := [0, 1, 2].map(func(weapon): return sprite.effect_capacity(weapon))
	sprite.set_beta_shots(true)
	for name in names:
		var art: CanvasTexture = sprite._optional_cached(name)
		check(art.diffuse_texture.resource_path == root_folder + "/" + name and art.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS and art.diffuse_texture.get_image().has_mipmaps(), "%s %s uses the redesign" % [kind, name])
		var frame: Array = sprite.cell_frame(name, 3)
		var old: Rect2 = before[name][2][0]
		check(frame[1] == before[name][2][1] and Rect2(frame[0].position / BetaArt.DENSITY, frame[0].size / BetaArt.DENSITY).is_equal_approx(Rect2(old.position / before[name][1], old.size / before[name][1])), "%s %s keeps the native cell and origin" % [kind, name])
		check(FileAccess.get_sha256(root_folder + "/" + name) == catalog.sheets[name].sha256 and FileAccess.get_sha256(folder + "/" + name) == catalog.sheets[name].source_sha256, "%s %s records both sheets" % [kind, name])
	check(capacity == [0, 1, 2].map(func(weapon): return sprite.effect_capacity(weapon)), "%s explosions keep their duration" % kind)
	sprite.set_beta_shots(false)
	check(names.all(func(name): return sprite._optional_cached(name) == before[name][0] and sprite.sheet_density.get(name, 1.0) == before[name][1] and sprite.cell_frame(name, 3) == before[name][2]), "Turning it off returns the same %s shot art" % kind)
	for change in [{"scale": 4}, {"size": [1, 1]}, {"source_size": [1, 1]}]:
		var broken: Dictionary = catalog.duplicate(true)
		var changed: String = catalog.sheets.keys()[0]
		broken.sheets[changed].merge(change, true)
		var loaded := BetaArt.validated_shots(root_folder, broken, kind, folder, sprite.meta)
		check(not loaded.has(changed) and loaded.size() == before.size() - 1, "Another %s keeps only that sheet original" % change.keys()[0])
	var foreign: Dictionary = catalog.duplicate(true)
	foreign.kind = "other"
	check(BetaArt.validated_shots(root_folder, foreign, kind, folder, sprite.meta).is_empty() and BetaArt.validated_shots(root_folder, {}, kind, folder, sprite.meta).is_empty(), "A foreign or missing catalog keeps every shot original")

func check_effects(sprites: Dictionary) -> void:
	for id in SHOT_IDS:
		var root_folder := str(Looks.look(id).beta)
		var catalog := BetaArt.read_catalog(root_folder)
		var effects := BetaArt.load_effects(root_folder)
		var names: Array = effects.keys()
		names.sort()
		check(names == EFFECTS.get(id, []), "Mobile %d has the expected new effects" % id)
		for name in names:
			var entry: Dictionary = catalog.effects[name]
			var art: CanvasTexture = effects[name]
			check(art.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS and art.diffuse_texture.get_image().has_mipmaps() and art.get_size() == load("res://" + str(entry.source)).get_size() * BetaArt.DENSITY, "Mobile %d %s keeps the client grid" % [id, name])
			check(FileAccess.get_sha256(root_folder + "/" + name) == entry.sha256 and FileAccess.get_sha256("res://" + str(entry.source)) == entry.source_sha256, "Mobile %d %s records both textures" % [id, name])
			for change in [{"scale": 4}, {"size": [1, 1]}, {"source_size": [1, 1]}, {"source": "missing.png"}]:
				var broken: Dictionary = catalog.duplicate(true)
				broken.effects[name].merge(change, true)
				check(not BetaArt.validated_effects(root_folder, broken).has(name), "Mobile %d %s with another %s stays original" % [id, name, change.keys()[0]])
	check(BetaArt.validated_effects("res://missing", {}).is_empty(), "No catalog keeps every effect original")
	var mage = sprites[1].laser_art
	var satellite = sprites[10].satellite_art
	var knight = sprites[15].ion_art
	var water = sprites[12].classic_art
	var client_water: Texture2D = water.water
	var ion: Rect2 = satellite.ion_source(27)
	var cells := {}
	for name in knight.textures:
		cells[name] = knight.cell(name, 13)
	for id in [1, 10, 12, 15]:
		sprites[id].set_beta_shots(true)
	check(water.water != client_water and mage.art != null and satellite.art.size() == 2 and knight.art.size() == 4, "The shots bring the effects drawn by code")
	check(satellite.ion_source(27) == Rect2(ion.position * BetaArt.DENSITY, ion.size * BetaArt.DENSITY), "The ASate satellite samples the same frame")
	for name in cells:
		var frame: Array = knight.cell(name, 13)
		check(frame[1] == cells[name][1] and frame[0] == Rect2(cells[name][0].position * BetaArt.DENSITY, cells[name][0].size * BetaArt.DENSITY), "Knight %s samples the same frame in the same place" % name)
	for id in [1, 10, 12, 15]:
		sprites[id].set_beta_shots(false)
	check(water.water == client_water and mage.art == null and satellite.art.is_empty() and knight.art.is_empty() and satellite.ion_source(27) == ion and cells.keys().all(func(name): return knight.cell(name, 13) == cells[name]), "Turning it off returns the client effects")

func check_sparks() -> void:
	var sparks = load("res://scripts/dragon_sparks.gd").new()
	var root_folder := str(Looks.look(14).beta)
	var catalog := BetaArt.read_catalog(root_folder)
	var spark := {"position": Vector2i(40, 50), "angle": 30, "age": 5}
	var native: Dictionary = sparks.quad(spark)
	check(sparks.shape(spark) == native, "The sparks start with the client texture")
	sparks.set_art(BetaArt.load_sparks(root_folder))
	var changed: Dictionary = sparks.shape(spark)
	check(sparks.art != null and sparks.art.get_size() == Vector2(768, 96) and sparks.art.get_image().has_mipmaps(), "The new sparks are a strip of eight frames")
	check(changed.points == native.points and changed.color == native.color, "The new sparks keep position, size, turn and fading")
	check(changed.uv == PackedVector2Array([Vector2(0.25, 0), Vector2(0.375, 0), Vector2(0.375, 1), Vector2(0.25, 1)]), "The new sparks keep the frame order")
	check(FileAccess.get_sha256(root_folder + "/Sparks.png") == catalog.sparks.sha256 and FileAccess.get_sha256("res://" + str(catalog.sparks.source)) == catalog.sparks.source_sha256, "The catalog records both spark textures")
	sparks.set_art(null)
	check(sparks.shape(spark) == native, "Turning it off returns the client sparks")
	for change in [{"size": [1, 1]}, {"file": "Missing.png"}]:
		var broken: Dictionary = catalog.duplicate(true)
		broken.sparks.merge(change, true)
		check(BetaArt.validated_sparks(root_folder, broken) == null, "Sparks with another %s stay original" % change.keys()[0])
	check(BetaArt.validated_sparks(root_folder, {}) == null, "No catalog keeps the client sparks")

func check_catalog() -> void:
	for id in BETA_IDS:
		var look: Dictionary = Looks.look(id)
		var folder := "res://assets/classic/mobiles/" + str(look.kind)
		var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder + "/frames.json"))
		# The body cell of the Nak lives in its script, not in frames.json.
		meta.merge(load("res://scripts/nak_sprite.gd").body_meta())
		var native: Texture2D = load(folder + "/CharacterSpritesheet.png")
		var catalog := BetaArt.read_catalog(str(look.beta))
		check(BetaArt.validated(look.beta, catalog, look.kind, folder, meta, native) != null, "%s catalog matches the native sheet" % look.kind)
		check(FileAccess.get_sha256(str(look.beta) + "/CharacterSpritesheet.png") == catalog.sha256 and FileAccess.get_sha256(folder + "/CharacterSpritesheet.png") == catalog.source.sha256, "%s catalog records both sheets" % look.kind)
		for change in [{"kind": "other"}, {"scale": 4}, {"version": 2}, {"columns": 19}, {"size": [1, 1]}, {"cell": [1, 1]}, {"frames_json": {}}]:
			var broken: Dictionary = catalog.duplicate(true)
			broken.merge(change, true)
			check(BetaArt.validated(look.beta, broken, look.kind, folder, meta, native) == null, "%s refuses a catalog with another %s" % [look.kind, change.keys()[0]])
		check(BetaArt.validated("res://assets/hd/beta/missing", catalog, look.kind, folder, meta, native) == null, "%s without the sheet stays original" % look.kind)
		check(BetaArt.validated(look.beta, {}, look.kind, folder, meta, native) == null, "%s without a catalog stays original" % look.kind)

func bodies(scene) -> Array:
	var held: Array = scene.sprites.keys().filter(func(id): return scene.sprites[id].get("beta") == true)
	held.sort()
	return held

## Distinct files the bodies in use come from.
func held_files(scene) -> Array:
	var files := {}
	for id in bodies(scene):
		files[str(scene.sprites[id].texture.resource_path).get_file()] = true
	return files.keys()

func no_body(scene) -> bool:
	return bodies(scene).is_empty()

## The room holds only the two figures it draws, whoever was picked before.
func check_room(scene) -> void:
	scene.vehicle = 4
	scene.cpu_vehicle = 5
	scene.show_menu()
	check(no_body(scene), "The room keeps the original bodies with the option off")
	scene.options.new_graphics = true
	scene.apply_options()
	check(bodies(scene) == [4, 5], "Turning the option on in the room previews both figures")
	scene.select_vehicle(11)
	scene.menu.figures.queue_redraw()
	await process_frame
	await process_frame
	check(bodies(scene) == [5, 11], "Another pick loads its body and releases the previous one")
	check(held_files(scene) == ["Idle.png"], "The room holds only the idle strips")
	scene.sprites.erase(11)
	check(scene.sprite_for(11).beta, "A sprite built later follows the option")
	scene.select_cpu_vehicle(scene.RoomChoice.RANDOM)
	scene.apply_mobile_bodies()
	check(bodies(scene) == [11], "The Random card needs no body")
	scene.select_cpu_vehicle(14)
	scene.begin_loading()
	check(scene.screen == "loading" and bodies(scene) == [11, 14] and held_files(scene) == ["Idle.png"], "The loading keeps both figures")
	var sheets: Array = [11, 14].map(func(id): return str(Looks.look(id).beta) + "/CharacterSpritesheet.png")
	var pending := func(path): return ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
	check(sheets.all(pending), "The loading reads the battle bodies in the background")
	scene.show_lobby()
	check(no_body(scene), "The lobby releases the bodies")
	check(not sheets.any(pending), "Leaving the loading drops the battle bodies")
	# A slow computer opens the battle with the bodies still being read. The wait
	# runs the pending redraws, which must not collect the same sheets.
	scene.vehicle = 4
	scene.cpu_vehicle = 8
	scene.show_menu()
	await process_frame
	await process_frame
	scene.begin_loading()
	scene._tick_loading(10.0)
	check(scene.screen == "match" and bodies(scene) == [4, 8] and held_files(scene) == ["CharacterSpritesheet.png"], "The battle waits for bodies still being read")
	check(scene.battle_sheets.is_empty(), "The battle collects every sheet of the loading")
	scene.show_lobby()
	scene.options.new_graphics = false
	scene.apply_options()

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
	check(scene.options.new_graphics and no_body(scene), "The lobby draws no mobile and loads no new body")
	panel.cancel_button.pressed.emit()
	await process_frame
	check(scene.options.new_graphics == false and no_body(scene), "Cancel restores the original art")
	await check_room(scene)
	scene.show_lobby_settings()
	await process_frame
	panel = scene.overlays.settings_popup
	panel.new_graphics.button_pressed = true
	panel.accept_button.pressed.emit()
	await process_frame
	var saved = Options.new(scene.options.path)
	saved.load_options()
	check(saved.new_graphics, "Save keeps the redesign on for the next launch")
	check(scene.sprite_for(2).beta_shots.is_empty(), "The lobby does not load the new shots")
	scene.vehicle = 2
	scene.cpu_vehicle = 14
	scene.show_menu()
	scene.start_match()
	check(bodies(scene) == [2, 14] and held_files(scene) == ["CharacterSpritesheet.png"], "The battle loads the bodies of its mobiles")
	check(not scene.sprite_for(2).beta_shots.is_empty(), "The battle loads the shots of its mobiles")
	check(not scene.sprite_for(14).beta_shots.is_empty() and scene.weather_art.dragon_sparks.art != null, "The Dragon in the battle brings its sparks")
	scene.options.new_graphics = false
	scene.apply_options()
	check(scene.sprite_for(2).beta_shots.is_empty(), "The option also turns the shots off during a battle")
	check(scene.weather_art.dragon_sparks.art == null, "The option also returns the client sparks")
	scene.options.new_graphics = true
	scene.apply_options()
	scene.show_menu()
	check(scene.sprite_for(2).beta_shots.is_empty() and scene.sprite_for(2).beta, "Back in the room the shots are released")
	for pair in [[3, 4], [5, 6], [1, 8], [9, 10], [15, 16], [7, 11], [12, 13]]:
		scene.vehicle = pair[0]
		scene.cpu_vehicle = pair[1]
		scene.show_menu()
		scene.start_match()
		check(pair.all(func(id): return not scene.sprite_for(id).beta_shots.is_empty()), "The battle loads the new shots of %s" % str(pair))
		check(scene.sprite_for(2).beta_shots.is_empty(), "Mobiles outside the battle hold no new shots")
		var crystal: Array = scene.sprite_for(7).beta_shots.keys()
		check(crystal == ["crystal.png"] if 9 in pair else (7 in pair) == (not crystal.is_empty()), "Only a battle with JD or Raon loads the crystal")
		check((scene.weather_art.lightning_beam_art.art != null) == (8 in pair), "Only a battle with Lightning loads its new bolt")
	scene.show_menu()
	check(SHOT_IDS.all(func(id): return scene.sprite_for(id).beta_shots.is_empty()), "Back in the room no shot stays loaded")
	var playbacks := audio_playbacks(scene.sound)
	scene.free()
	await await_audio_release(playbacks)
