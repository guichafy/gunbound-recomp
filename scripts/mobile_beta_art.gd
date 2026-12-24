extends RefCounted
## Optional redesign of a mobile body, shots and explosions (ADR-HD-BETA). Each
## sheet keeps the native grid at DENSITY; frames.json still owns poses, pivots
## and timing. A sheet that disagrees with the catalog stays original.
const DENSITY := 3.0
const ATLAS := "CharacterSpritesheet.png"
const LIGHT := "CharacterSpritesheetLight.png"

static func load_sheet(root: String, kind: String, folder: String, meta: Dictionary, native: Texture2D) -> Texture2D:
	return validated(root, read_catalog(root), kind, folder, meta, native)

## A mobile may have new shots before its new body.
static func has_body(root: String) -> bool:
	return ResourceLoader.exists(root + "/" + ATLAS)

static func read_catalog(root: String) -> Dictionary:
	return preload("res://scripts/mobile_smooth_art.gd").read_catalog(root)

## Hull light of Nak and Grub (tank3l/tank13l) on the grid of the new body. It
## belongs to the body, so it is not one of the shot sheets.
static func load_light(root: String, kind: String, folder: String, meta: Dictionary) -> Texture2D:
	return validated_light(root, read_catalog(root), kind, folder, meta)

static func validated_light(root: String, catalog: Dictionary, kind: String, folder: String, meta: Dictionary) -> Texture2D:
	var entry = catalog.get("light")
	if not entry is Dictionary or not matches(catalog, kind, folder) or entry.get("scale") != DENSITY:
		return null
	var native_path := folder + "/" + LIGHT
	var path := root + "/" + LIGHT
	if entry.get("source") != native_path.trim_prefix("res://") or not ResourceLoader.exists(native_path) or not ResourceLoader.exists(path):
		return null
	var info: Dictionary = meta.get("hull_light", meta.get("sheets", {}).get(LIGHT, {}))
	var size: Vector2 = load(native_path).get_size()
	if entry.get("cell") != info.get("cell") or entry.get("source_size") != [size.x, size.y] or entry.get("size") != [size.x * DENSITY, size.y * DENSITY]:
		return null
	var light: Texture2D = load(path)
	return light if light != null and light.get_size() == size * DENSITY else null

## Redesigned sheets are always reduced on screen, unlike the nearest native pixels.
static func canvas(source: Texture2D) -> CanvasTexture:
	var result := CanvasTexture.new()
	result.diffuse_texture = source
	result.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return result

## The catalog belongs to this mobile and to the frames.json in use.
static func matches(catalog: Dictionary, kind: String, folder: String) -> bool:
	if catalog.get("version") != 1 or catalog.get("scale") != DENSITY or catalog.get("kind") != kind:
		return false
	var frames = catalog.get("frames_json")
	return frames is Dictionary and frames.get("file") == folder.trim_prefix("res://") + "/frames.json" and frames.get("sha256") == FileAccess.get_sha256(folder + "/frames.json")

## Shots and explosions by sheet name; anything that disagrees is left out.
static func load_shots(root: String, kind: String, folder: String, meta: Dictionary) -> Dictionary:
	return validated_shots(root, read_catalog(root), kind, folder, meta)

static func validated_shots(root: String, catalog: Dictionary, kind: String, folder: String, meta: Dictionary) -> Dictionary:
	var result := {}
	if not catalog.get("sheets") is Dictionary or not matches(catalog, kind, folder):
		return result
	for name in catalog.sheets:
		var entry = catalog.sheets[name]
		var path := root + "/" + str(name)
		var native_path := folder + "/" + str(name)
		if not entry is Dictionary or not meta.get("sheets", {}).has(name) or entry.get("scale") != DENSITY or not ResourceLoader.exists(path) or not ResourceLoader.exists(native_path):
			continue
		var native: Texture2D = load(native_path)
		var size := native.get_size()
		if entry.get("source_size") != [size.x, size.y] or entry.get("size") != [size.x * DENSITY, size.y * DENSITY]:
			continue
		var sheet: Texture2D = load(path)
		if sheet != null and sheet.get_size() == size * DENSITY:
			result[name] = sheet
	return result

## Effects drawn by code (Mage ribbon, satellites, Lightning bolt): the whole
## texture on the same grid, ready to draw. Anything that disagrees is left out.
static func load_effects(root: String) -> Dictionary:
	return validated_effects(root, read_catalog(root))

static func validated_effects(root: String, catalog: Dictionary) -> Dictionary:
	var result := {}
	if catalog.get("version") != 1 or not catalog.get("effects") is Dictionary:
		return result
	for name in catalog.effects:
		var entry = catalog.effects[name]
		var path := root + "/" + str(name)
		if not entry is Dictionary or entry.get("scale") != DENSITY or not ResourceLoader.exists(path) or not ResourceLoader.exists("res://" + str(entry.get("source"))):
			continue
		var size: Vector2 = load("res://" + str(entry.source)).get_size()
		var art: Texture2D = load(path)
		if entry.get("source_size") == [size.x, size.y] and entry.get("size") == [size.x * DENSITY, size.y * DENSITY] and art != null and art.get_size() == size * DENSITY:
			result[name] = canvas(art)
	return result

## Dragon S1/S2 sparks: a strip with the eight frames of the CrashTexture row.
static func load_sparks(root: String) -> Texture2D:
	return validated_sparks(root, read_catalog(root))

static func validated_sparks(root: String, catalog: Dictionary) -> Texture2D:
	var entry = catalog.get("sparks")
	if catalog.get("version") != 1 or not entry is Dictionary:
		return null
	var path := root + "/" + str(entry.get("file"))
	if not ResourceLoader.exists(path):
		return null
	var strip: Texture2D = load(path)
	return strip if strip != null and entry.get("size") == [strip.get_size().x, strip.get_size().y] else null

static func validated(root: String, catalog: Dictionary, kind: String, folder: String, meta: Dictionary, native: Texture2D) -> Texture2D:
	if native == null or not matches(catalog, kind, folder):
		return null
	var source_folder := folder.trim_prefix("res://")
	var source = catalog.get("source")
	var size := native.get_size()
	if not source is Dictionary or source.get("file") != source_folder + "/" + ATLAS or source.get("size") != [size.x, size.y]:
		return null
	var cell = meta.get("cell")
	if cell == null or catalog.get("cell") != cell or catalog.get("columns") != size.x / float(cell[0]) or catalog.get("rows") != size.y / float(cell[1]):
		return null
	if catalog.get("size") != [size.x * DENSITY, size.y * DENSITY]:
		return null
	var path := root + "/" + ATLAS
	if not ResourceLoader.exists(path):
		return null
	var sheet: Texture2D = load(path)
	return sheet if sheet != null and sheet.get_size() == size * DENSITY else null
