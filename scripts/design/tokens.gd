extends RefCounted
## Design system values (REQ-DS-1). `assets/design/tokens.json` is the single
## source: screens ask for a name and never write a colour, size or radius.

const PATH := "res://assets/design/tokens.json"
static var data: Dictionary = _read()
static var _colors: Dictionary = {}

static func _read() -> Dictionary:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	assert(parsed is Dictionary, "assets/design/tokens.json is missing or invalid")
	return parsed if parsed is Dictionary else {}

static func version() -> String:
	return str(data.get("version", ""))

static func color(name: String, alpha: float = -1.0) -> Color:
	if not _colors.has(name):
		assert(data.colors.has(name), "Unknown design colour: " + name)
		_colors[name] = Color(str(data.colors.get(name, "#ff00ff")))
	var value: Color = _colors[name]
	return value if alpha < 0.0 else Color(value, alpha)

static func size(name: String) -> int:
	return int(data.font.sizes[name])

static func radius(name: String) -> int:
	return int(data.radius[name])

## Spacing scale, step 1 to 6.
static func space(step: int) -> int:
	return int(data.space[clampi(step, 1, data.space.size()) - 1])

static func border() -> int:
	return int(data.border)

static func touch() -> float:
	return float(data.touch.logical)

static func motion(name: String) -> float:
	return float(data.motion[name])

static func base() -> Vector2:
	return Vector2(data.layout.base[0], data.layout.base[1])

static func luminance(value: Color) -> float:
	var linear := value.srgb_to_linear()
	return 0.2126 * linear.r + 0.7152 * linear.g + 0.0722 * linear.b

## WCAG contrast ratio.
static func contrast(a: Color, b: Color) -> float:
	var x := luminance(a)
	var y := luminance(b)
	return (maxf(x, y) + 0.05) / (minf(x, y) + 0.05)
