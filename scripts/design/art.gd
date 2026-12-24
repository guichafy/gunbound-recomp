extends RefCounted
## Único carregador da arte nova (ADR-170). Recebe o caminho da imagem original
## e devolve a versão refeita com o MESMO tamanho lógico: recortes, posições e
## grades de quem desenha não mudam. Sem versão válida, ou com "Novos gráficos"
## desligado, devolve a original.
const CATALOG := "res://assets/hd/beta/art.json"
const SCALES := [2.0, 3.0, 4.0]

## Folhas maiores que isto usam metade da densidade no celular (ADR-174).
const PHONE_PIXELS := 1_000_000

static var enabled := false
static var phone := OS.has_feature("mobile")
static var _assets: Dictionary = {}
static var _loaded := false
# Fraco de propósito: a memória volta quando a última tela solta a textura.
static var _live: Dictionary = {}

static func parse(value: Variant) -> Dictionary:
	if not value is Dictionary or value.get("version") != 1 or not value.get("assets") is Dictionary:
		return {}
	return value.assets

static func assets() -> Dictionary:
	if not _loaded:
		_loaded = true
		if FileAccess.file_exists(CATALOG):
			_assets = parse(JSON.parse_string(FileAccess.get_file_as_string(CATALOG)))
	return _assets

static func entry(path: String) -> Dictionary:
	var info = assets().get(path.trim_prefix("res://"))
	if not info is Dictionary or not info.get("size") is Array or info["size"].size() != 2 or not info.get("scale") in SCALES:
		return {}
	return info if ResourceLoader.exists("res://" + str(info.get("file", ""))) else {}

static func has(path: String) -> bool:
	return enabled and not entry(path).is_empty()

## Arte refeita, sem reduzir. O terreno edita esta cópia nas crateras.
static func image(path: String) -> Image:
	return image_of(entry(path)) if enabled else null

static func image_of(info: Dictionary) -> Image:
	if info.is_empty():
		return null
	var source = load("res://" + str(info.file))
	if not source is Image:
		return null
	var expected := Vector2i(Vector2(info["size"][0], info["size"][1]) * float(info.scale))
	return source if source.get_size() == expected else null

## A arte refeita de `path`, ou `native` (por padrão a original).
static func texture(path: String, native: Texture2D = null) -> Texture2D:
	var fresh := remade(path)
	if fresh != null:
		return fresh
	return native if native != null or not ResourceLoader.exists(path) else load(path)

static func remade(path: String) -> Texture2D:
	if not enabled or path.is_empty():
		return null
	var info := entry(path)
	if info.is_empty():
		return null
	var key := str(info.file)
	var kept = _live[key].get_ref() if _live.has(key) else null
	if kept != null:
		return kept
	return keep(key, lighten(image_of(info), float(info.scale)), Vector2i(int(info["size"][0]), int(info["size"][1])))

## Arte nova sem par no cliente (as laterais do cenário), em 3×.
static func side(file: String, logical: Vector2i) -> Texture2D:
	var kept = _live[file].get_ref() if _live.has(file) else null
	if kept != null:
		return kept
	var source = load(file) if ResourceLoader.exists(file) else null
	return keep(file, lighten(source, 3.0), logical) if source is Image and source.get_size() == logical * 3 else null

static func lighten(source: Image, scale: float) -> Image:
	if source == null or not phone or scale <= 2.0 or source.get_width() * source.get_height() <= PHONE_PIXELS:
		return source
	var half: Image = source.duplicate()
	half.clear_mipmaps()
	half.shrink_x2()
	return half

static func keep(key: String, source: Image, logical: Vector2i) -> Texture2D:
	var result := dense(source, logical)
	if result != null:
		_live[key] = weakref(result)
	return result

## Mais pixels no mesmo tamanho lógico, com filtro próprio: a arte refeita é
## reduzida na tela mesmo onde a original usa o vizinho mais próximo.
static func dense(source: Image, logical: Vector2i) -> CanvasTexture:
	if source == null:
		return null
	var copy: Image = source.duplicate()
	if copy.is_compressed():
		copy.decompress()
	copy.convert(Image.FORMAT_RGBA8)
	copy.generate_mipmaps()
	var diffuse := ImageTexture.create_from_image(copy)
	diffuse.set_size_override(logical)
	var result := CanvasTexture.new()
	result.diffuse_texture = diffuse
	result.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return result
