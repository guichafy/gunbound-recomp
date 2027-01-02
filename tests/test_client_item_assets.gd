extends "res://tests/support/suite.gd"

func run() -> void:
	var ItemArt = load("res://scripts/item_art.gd")
	var art = ItemArt.new()
	check(art.textures["ItemDual.png"].resource_path == "res://assets/xfs/items/ItemDual.png", "Dual uses the client extraction")
	check(art.textures["TeleportBullet.png"].resource_path == "res://assets/xfs/items/TeleportBullet.png", "Beacon uses the client extraction")
	check(not art.textures.has("TeleportFlame.png"), "No generated HD flame stays active")
	var fallback = ItemArt.new("res://.tools/missing-client-items/")
	for name in art.textures:
		check(fallback.textures[name] == fallback.originals[name], "Missing native asset falls back: " + name)
	check(ItemArt.client_texture("res://assets/xfs/maps/mos/background.png", Vector2(73, 36), art.originals["ItemDual.png"]) == art.originals["ItemDual.png"], "Invalid dimensions fall back without changing the UI window")
	for id in load("res://scripts/items.gd").ORDER:
		for frame in range(4):
			check(art.button_frame(id, frame).region.size == Vector2(art.button_width(id), 36), "Client button keeps logical rectangle: %s/%d" % [id, frame])
	check(art.region("MatchStatus.png", Rect2(0, 0, 217, 35)).region == Rect2(0, 0, 217, 38), "Locked banner uses the entire native raster")
	for banner_path in ["res://assets/xfs/items/MatchStatus.png", "res://assets/hd/beta/art/xfs/items/MatchStatus.webp"]:
		var loaded = load(banner_path)
		var locked_img: Image = loaded if loaded is Image else loaded.get_image()
		if locked_img != null and locked_img.is_compressed():
			locked_img.decompress()
		var transparent_pixels := 0
		var dark_pixels := 0
		if locked_img != null:
			for y in locked_img.get_height():
				for x in locked_img.get_width():
					var pixel := locked_img.get_pixel(x, y)
					if pixel.a < 0.99:
						transparent_pixels += 1
					elif pixel.r < 0.05 and pixel.g < 0.05 and pixel.b < 0.05:
						dark_pixels += 1
		check(locked_img != null and transparent_pixels == 0 and dark_pixels > 1000, "ADR-191 ITEM LOCKED banner preserves opaque black text and borders: " + banner_path)
	check(art.using_textures["bigfoot"].diffuse_texture.resource_path.begins_with(ItemArt.ORIGINALS), "Unproven UsingItem aura remains a declared original adaptation")
	finish("CLIENT ITEM ASSETS CHECKS")
