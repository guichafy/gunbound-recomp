extends RefCounted
## Optional redesign of a mobile body, shots and explosions (ADR-HD-BETA). Each
## sheet keeps the native grid at DENSITY; frames.json still owns poses, pivots
## and timing. A sheet that disagrees with the catalog stays original.
const DENSITY := 3.0
const ATLAS := "CharacterSpritesheet.png"
const LIGHT := "CharacterSpritesheetLight.png"
const IDLE := "Idle.png"
const IDLE_LIGHT := "IdleLight.png"

static func load_sheet(root: String, kind: String, folder: String, meta: Dictionary, native: Texture2D) -> Texture2D:
	return validated(root, read_catalog(root), kind, folder, meta, native)

## Only the idle frames, for the screens that draw nothing else: a few percent of
## the sheet (scripts/build_mobile_idle_hd.py). Empty when it disagrees.
static func load_idle(root: String, kind: String, folder: String) -> Dictionary:
	return validated_idle(root, read_catalog(root), kind, folder)

static func validated_idle(root: String, catalog: Dictionary, kind: String, folder: String) -> Dictionary:
	var entry = catalog.get("idle")
	if not entry is Dictionary or not matches(catalog, kind, folder) or not entry.get("frames") is Array or entry.frames.is_empty():
		return {}
	var body := idle_sheet(root + "/" + IDLE, entry, catalog.get("sha256"))
	return {"texture": body, "frames": PackedInt32Array(entry.frames)} if body != null else {}

## Hull light of the same frames; only the Grub has any in the idle.
static func load_idle_light(root: String, kind: String, folder: String) -> Texture2D:
	var catalog := read_catalog(root)
	var idle = catalog.get("idle")
	if not idle is Dictionary or not idle.get("light") is Dictionary or not catalog.get("light") is Dictionary or not matches(catalog, kind, folder):
		return null
	return idle_sheet(root + "/" + IDLE_LIGHT, idle.light, catalog.light.get("sha256"))

static func idle_sheet(path: String, entry: Dictionary, source_sha256: Variant) -> Texture2D:
	if source_sha256 == null or entry.get("source_sha256") != source_sha256 or not ResourceLoader.exists(path):
		return null
	var sheet: Texture2D = load(path)
	return sheet if sheet != null and entry.get("size") == [sheet.get_size().x, sheet.get_size().y] else null

## Battle bodies take hundreds of milliseconds to read: the loading screen asks
## for them on a worker. Each path must then go through fetch or release.
static func request(root: String) -> Array:
	var paths: Array = [root + "/" + ATLAS, root + "/" + LIGHT].filter(func(path): return ResourceLoader.exists(path))
	for path in paths:
		ResourceLoader.load_threaded_request(path)
	return paths

static func requested(path: String) -> bool:
	return ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE

static func fetch(path: String) -> Texture2D:
	return ResourceLoader.load_threaded_get(path) if requested(path) else load(path)

static func release(paths: Array) -> void:
	for path in paths:
		if requested(path):
			ResourceLoader.load_threaded_get(path)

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
	var light := fetch(path)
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
	var sheet := fetch(path)
	return sheet if sheet != null and sheet.get_size() == size * DENSITY else null
