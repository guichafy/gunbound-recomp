extends RefCounted
## Optional redesign of a mobile body (ADR-HD-BETA). The sheet keeps the
## native grid at DENSITY; frames.json still owns poses, pivots and timing.
## Any disagreement with the catalog returns null and the mobile stays original.
const DENSITY := 3.0
const ATLAS := "CharacterSpritesheet.png"

static func load_sheet(root: String, kind: String, folder: String, meta: Dictionary, native: Texture2D) -> Texture2D:
	return validated(root, read_catalog(root), kind, folder, meta, native)

static func read_catalog(root: String) -> Dictionary:
	return preload("res://scripts/mobile_smooth_art.gd").read_catalog(root)

static func validated(root: String, catalog: Dictionary, kind: String, folder: String, meta: Dictionary, native: Texture2D) -> Texture2D:
	if native == null or catalog.get("version") != 1 or catalog.get("scale") != DENSITY or catalog.get("kind") != kind:
		return null
	var source_folder := folder.trim_prefix("res://")
	var frames = catalog.get("frames_json")
	var source = catalog.get("source")
	if not frames is Dictionary or frames.get("file") != source_folder + "/frames.json" or frames.get("sha256") != FileAccess.get_sha256(folder + "/frames.json"):
		return null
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
