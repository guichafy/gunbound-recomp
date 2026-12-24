extends RefCounted
## Rounded boxes drawn by code: vertical gradient, ink outline, top light and
## soft shadow, baked once at 3x as nine patches. The texture keeps its logical
## size (set_size_override), so the corners stay sharp at 2K.

const DENSITY := 3
static var _cache: Dictionary = {}

## `spec`: top, bottom, line (colours); radius, line_width, shadow (pixels);
## light (0..1, top edge); pad (Vector2 content margin); drop (shadow offset).
static func box(spec: Dictionary) -> StyleBoxTexture:
	var key := str(spec)
	if _cache.has(key):
		return _cache[key]
	var radius := float(spec.get("radius", 10))
	var shadow := float(spec.get("shadow", 0))
	var width := float(spec.get("line_width", 2))
	var corner := ceilf(maxf(radius, width)) + 2.0
	var margin := corner + shadow
	var side := int(margin * 2.0 + 4.0)
	var image := _bake(side, spec, radius, width, shadow)
	var texture := ImageTexture.create_from_image(image)
	texture.set_size_override(Vector2i(side, side))
	var style := StyleBoxTexture.new()
	style.texture = texture
	style.set_texture_margin_all(margin)
	style.set_expand_margin_all(shadow)
	var pad: Vector2 = spec.get("pad", Vector2(12, 8))
	style.content_margin_left = pad.x
	style.content_margin_right = pad.x
	style.content_margin_top = pad.y
	style.content_margin_bottom = pad.y
	_cache[key] = style
	return style

static func _bake(side: int, spec: Dictionary, radius: float, width: float, shadow: float) -> Image:
	var n := side * DENSITY
	var top: Color = spec.top
	var bottom: Color = spec.get("bottom", top)
	var line: Color = spec.get("line", Color.TRANSPARENT)
	var light := float(spec.get("light", 0.0))
	var drop := float(spec.get("drop", shadow * 0.35))
	var dark := Color(0.0, 0.05, 0.09, float(spec.get("shadow_alpha", 0.45)))
	var half := float(side) * 0.5 - shadow
	var image := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		var py := (y + 0.5) / DENSITY - side * 0.5
		var ratio := clampf((py + half) / (half * 2.0), 0.0, 1.0)
		var base := top.lerp(bottom, ratio)
		# Left half only; the box is symmetric in x.
		for x in range(0, (n + 1) / 2):
			var px := (x + 0.5) / DENSITY - side * 0.5
			var distance := _distance(px, py, half, radius)
			var fill := clampf(0.5 - distance * DENSITY, 0.0, 1.0)
			var inner := clampf(0.5 - (distance + width) * DENSITY, 0.0, 1.0)
			var color := base
			if light > 0.0:
				# A one pixel light under the top outline gives the panel its lip.
				var lip := clampf(1.0 - absf(_distance(px, py - 1.6, half - width, maxf(1.0, radius - width))) / 1.1, 0.0, 1.0)
				if py < -half + radius + 2.0:
					color = color.lerp(Color(1, 1, 1, color.a), lip * light)
			color = Color(line.r, line.g, line.b, line.a).lerp(color, inner) if width > 0.0 and line.a > 0.0 else color
			var out := Color(color, color.a * fill)
			if shadow > 0.0 and fill < 1.0:
				var spread := _distance(px, py - drop, half, radius)
				var amount := clampf(1.0 - (spread + 1.0) / shadow, 0.0, 1.0)
				var under := dark.a * amount * amount
				var alpha := out.a + under * (1.0 - out.a)
				if alpha > 0.0:
					out = Color((out.r * out.a + dark.r * under * (1.0 - out.a)) / alpha, (out.g * out.a + dark.g * under * (1.0 - out.a)) / alpha, (out.b * out.a + dark.b * under * (1.0 - out.a)) / alpha, alpha)
			if out.a > 0.0:
				image.set_pixel(x, y, out)
				image.set_pixel(n - 1 - x, y, out)
	return image

static func _distance(px: float, py: float, half: float, radius: float) -> float:
	var qx := absf(px) - half + radius
	var qy := absf(py) - half + radius
	return Vector2(maxf(qx, 0.0), maxf(qy, 0.0)).length() + minf(maxf(qx, qy), 0.0) - radius
