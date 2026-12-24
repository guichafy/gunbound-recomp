extends "res://tests/support/suite.gd"
## REQ-DS-1: the switch replaces every drawn image by a denser one of
## the same logical size. Off is the default, and nothing in the model changes.
const Art = preload("res://scripts/design/art.gd")
const Tokens = preload("res://scripts/design/tokens.gd")
const Maps = preload("res://scripts/maps.gd")
const Terrain = preload("res://scripts/terrain.gd")
const Scenery = preload("res://scripts/design/scenery.gd")
const AvatarArt = preload("res://scripts/avatar_art.gd")
const PROFILE := "res://.tools/new-graphics/test.json"

func run() -> void:
	check_loader()
	check_corners()
	check_scenery()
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

## REQ-DS-6: a rounded piece ends in transparency, not in leftovers of the
## screen it was cut from, and the lobby has no hole behind the buttons.
func check_corners() -> void:
	Art.enabled = true
	var lobby := "assets/classic/lobby/b_gamelist_%s.png"
	var pieces := {"assets/classic/room/settings/room_footer_shell_clear.png": 107}
	for name in ["exit", "ranking", "avatar", "create", "join"]:
		pieces[lobby % name] = 107
	for name in ["exit", "changeteam", "startgame"]:
		pieces["assets/classic/room/b_ready_%s.png" % name] = 107
	for name in ["prev", "next"]:
		pieces["assets/classic/room/b_ready_map%s.png" % name] = 28
	for name in ["exit", "buddygame", "cashcharge", "up", "down"]:
		for frame in 4:
			pieces["assets/xfs/shop/b_store_%s/%03d.png" % [name, frame]] = 0
	for path in pieces:
		var image: Image = Art.image(path)
		var scale := int(Art.entry(path).scale)
		var wide: int = pieces[path] * scale if pieces[path] > 0 else image.get_width()
		var clean := true
		for left in range(0, image.get_width(), wide):
			for x in [left, left + 1, left + wide - 2, left + wide - 1]:
				for y in [0, 1, image.get_height() - 2, image.get_height() - 1]:
					clean = clean and image.get_pixel(x, y).a < 0.05
		check(clean, "Transparent corners: " + path)
	var back: Image = Art.image("assets/classic/lobby/back.png")
	var solid := true
	for x in range(0, back.get_width(), 6):
		for y in range(0, back.get_height(), 6):
			solid = solid and back.get_pixel(x, y).a > 0.99
	check(solid, "The lobby scenery continues behind the rounded buttons")
	Art.enabled = false

## REQ-DS-5: the scenery goes on beyond the 800×600 stage.
func check_scenery() -> void:
	Art.enabled = false
	check(not Scenery.available(), "The classic screen keeps its flat sides")
	Art.enabled = true
	check(Scenery.available(), "Both sides of the scenery load")
	for file in Scenery.FILES:
		check(Art.side(file, Vector2i(int(Scenery.SIDE), 600)).get_size() == Vector2(Scenery.SIDE, 600), "Side strip covers the stage height: " + file)
	check((800.0 + 2.0 * Scenery.SIDE) / 600.0 >= 20.0 / 9.0, "The strips reach a 20:9 screen")
	check(Art.side("res://assets/nothing.webp", Vector2i(268, 600)) == null, "A missing strip falls back to the flat sides")
	check(Scenery.wide(Vector2(1920, 1080)) and not Scenery.wide(Vector2(1280, 800)) and not Scenery.wide(Vector2(1024, 768)), "Only a window wider than the stage opens the sides")
	Art.enabled = false
	check(not Scenery.available(), "Turning it off lets the strips go")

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
	var window: Window = root
	var opened := window.size
	var keep := window.content_scale_aspect
	for shape in [Vector2i(1920, 1080), Vector2i(2400, 1080), Vector2i(1280, 800)]:
		window.size = shape
		scene.fit_front()
		scene.fit_front()
		if window.size != shape:
			continue # Sem janela de verdade a regra já foi conferida acima.
		var area: Rect2 = scene.visible_rect()
		var wide := Scenery.wide(Vector2(shape))
		check((window.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_EXPAND) == wide, "The room uses the whole window: %s" % shape)
		check(area.grow(0.6).encloses(Rect2(0, 0, 1280, 800)) and absf(area.get_center().x - 640.0) < 1.0, "The stage stays whole and centred: %s" % shape)
	window.size = opened
	scene.resume_platform()
	var card: Control = scene.root.get_node("PlatformResume")
	check(card.get_child(0).size == Scenery.VEIL.size, "The resume veil covers the wide scenery")
	card.free()
	scene.lifecycle.confirm_resume()
	check(sizes(scene.hud.textures) == hud, "HUD images keep their logical size")
	check(sizes(scene.item_art.textures) == items, "Item images keep their logical size")
	scene.opening = 0
	scene.start_match()
	check(scene.model.terrain != null, "A match starts")
	scene.fit_front()
	check(window.content_scale_aspect == keep and scene.transform == Transform2D.IDENTITY, "The battle keeps its frame")
	var shot: Control = scene.weapon_buttons[1]
	var note: Control = shot.get_meta("dica")
	shot.mouse_entered.emit()
	var footer: float = scene.HudArt.Layout.FOOTER.position.y
	check(note.visible and note.position.y + note.size.y <= footer and shot.tooltip_text.is_empty(), "The weapon hint stays above the bar")
	shot.mouse_exited.emit()
	check(not note.visible, "The hint leaves with the mouse")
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
