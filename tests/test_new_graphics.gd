extends "res://tests/support/suite.gd"
## REQ-DS-1: the switch replaces every drawn image by a denser one of
## the same logical size. Off is the default, and nothing in the model changes.
const Art = preload("res://scripts/design/art.gd")
const Tokens = preload("res://scripts/design/tokens.gd")
const Maps = preload("res://scripts/maps.gd")
const Terrain = preload("res://scripts/terrain.gd")
const AvatarArt = preload("res://scripts/avatar_art.gd")
const PROFILE := "res://.tools/new-graphics/test.json"

func run() -> void:
	check_loader()
	check_terrain()
	check_avatars()
	await check_scene()
	Art.enabled = false
	finish("NEW GRAPHICS CHECKS")

func check_loader() -> void:
	check(not Art.enabled, "The new graphics start off")
	check(Art.parse(null).is_empty() and Art.parse({"version": 2, "assets": {}}).is_empty(), "A foreign catalog is ignored")
	var folders := {}
	for path in Art.assets():
		var native: Texture2D = load("res://" + path)
		Art.enabled = false
		check(Art.remade(path) == null and Art.texture("res://" + path) == native, "Off keeps the original: " + path)
		var folder: String = str(path).get_base_dir()
		if folders.has(folder) or "xfs/maps" in folder:
			continue
		folders[folder] = true
		Art.enabled = true
		var fresh := Art.texture("res://" + path)
		check(fresh is CanvasTexture and fresh.get_size() == native.get_size(), "Same logical size: " + path)
		check(Art.image(path) != null and Vector2(Art.image(path).get_size()) == native.get_size() * float(Art.entry(path).scale), "More pixels: " + path)
	Art.enabled = true
	check(not Art.phone, "The desktop keeps the full density")
	Art.phone = true
	var thor := "res://assets/xfs/thor/ThorBody.png"
	var light := Art.texture(thor) as CanvasTexture
	check(light != null and light.get_size() == load(thor).get_size(), "A phone keeps the logical size")
	check(light != null and light.diffuse_texture.get_image().get_width() == Art.image(thor).get_width() / 2, "A phone uses half the density in large sheets")
	Art.phone = false
	light = null
	check(Art.texture("res://assets/nothing.png", null) == null, "A missing image stays missing")
	var kept: Texture2D = load("res://assets/art/background.png")
	check(Art.texture("res://assets/art/background.png", kept) == kept, "An image without redesign keeps the native one")
	Art.enabled = false

func check_terrain() -> void:
	for id in ["miramo_town_a", "cave_a"]:
		Art.enabled = false
		var before = Terrain.new()
		check(before.load_map(id), "Map loads: " + id)
		Art.enabled = true
		var after = Terrain.new()
		check(after.load_map(id), "Map loads with new graphics: " + id)
		check(before.cells == after.cells and before.WIDTH == after.WIDTH and before.HEIGHT == after.HEIGHT, "Collision is identical: " + id)
		check(before.visual_rect == after.visual_rect, "The ground is drawn in the same place: " + id)
		check(after.visual.get_width() == before.visual.get_width() * 2, "The ground has more pixels: " + id)
		var point := Vector2(before.WIDTH, before.HEIGHT)
		before.carve(point, 40.0)
		after.carve(point, 40.0)
		check(before.cells == after.cells, "A crater removes the same ground: " + id)
	Art.enabled = false

func check_avatars() -> void:
	var art = AvatarArt.new()
	var catalog = AvatarArt.catalog
	var set_data: Dictionary = catalog.defaults(0)
	Art.enabled = false
	check(art.sample(set_data, 0.0).all(func(part): return not part.hd), "Off draws the client pieces")
	Art.enabled = true
	check(art.sample(set_data, 0.0).all(func(part): return part.hd), "On draws the HD pieces")
	var moving := 0
	for item in catalog.entries.values():
		if item.get("source") != "xfs" or item.get("layers", []).is_empty():
			continue
		check(art.xfs_hd.complete(item), "Every layer has an HD piece: " + str(item.key))
		var first: Transform2D = art.xfs_hd.motion(item.key, 0, 0.0)
		var cycle: float = item.layers[0].frames.size() * 0.1
		check(first.is_equal_approx(art.xfs_hd.motion(item.key, 0, 0.0)), "Motion depends only on the clock")
		for step in 6:
			if not first.is_equal_approx(art.xfs_hd.motion(item.key, 0, cycle * step / 6.0)):
				moving += 1
				break
	check(moving > 400, "The HD pieces sway like the client ones")
	Art.enabled = false

func check_scene() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PROFILE.get_base_dir()))
	for suffix in [".json", "-options.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PROFILE.trim_suffix(".json") + suffix))
	var scene = load("res://scenes/main.tscn").instantiate()
	scene.profile = load("res://scripts/profile.gd").new(PROFILE)
	scene.options = load("res://scripts/options.gd").new(PROFILE.trim_suffix(".json") + "-options.json")
	scene.sound = load("res://scripts/sound.gd").new()
	scene.sound.muted = true
	root.add_child(scene)
	scene.set_process(false)
	scene.show_menu()
	await process_frame
	check(not Art.enabled, "The scene follows the saved choice")
	var before := layout(scene)
	var hud: Dictionary = sizes(scene.hud.textures)
	var items: Dictionary = sizes(scene.item_art.textures)
	scene.options.new_graphics = true
	scene.sync_art()
	scene.show_menu()
	await process_frame
	check(Art.enabled, "Choosing New Graphics takes effect in the room")
	check(layout(scene) == before, "The room keeps every control in place")
	check(sizes(scene.hud.textures) == hud, "HUD images keep their logical size")
	check(sizes(scene.item_art.textures) == items, "Item images keep their logical size")
	scene.opening = 0
	scene.start_match()
	check(scene.model.terrain != null, "A match starts")
	scene.options.new_graphics = false
	scene.sync_art()
	check(Art.enabled, "The art never changes during a match")
	scene.show_menu()
	scene.sync_art()
	scene.show_menu()
	await process_frame
	check(not Art.enabled and layout(scene) == before, "Turning it off restores the original room")
	var playbacks := audio_playbacks(scene.sound)
	scene.queue_free()
	await process_frame
	await await_audio_release(playbacks)

func sizes(textures: Dictionary) -> Dictionary:
	var result := {}
	for name in textures:
		result[name] = textures[name].get_size() if textures[name] != null else Vector2.ZERO
	return result

## Position and size of every visible control, in tree order.
func layout(scene: Node) -> Array:
	var result: Array = []
	for node in scene.find_children("*", "Control", true, false):
		if node.is_visible_in_tree() and (node is BaseButton or node is TextureRect):
			result.append([node.get_class(), node.global_position.round(), node.size.round()])
	return result
