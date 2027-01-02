extends RefCounted
## Pixel mask is the single source of truth for both drawing and collision.

const Art = preload("res://scripts/design/art.gd")
const Maps = preload("res://scripts/maps.gd")
const SCALE := 2
# Grid size in cells: procedural arena 640×400; a map uses its native foreground size.
var WIDTH := 640
var HEIGHT := 400
# Topography.cs: ring beyond the crater darkened by BlastBlackmaskExplosionRadiusColorFactor.
const BLACKMASK_RADIUS := 3.0
const BLACKMASK_FACTOR := 0.4
var cells := PackedByteArray()
# Aduka's native point sampler needs the original1px alpha, including odd pixels.
# Other families keep their existing grid contract. Copies own both masks.
var native_cells := PackedByteArray()
static var native_cache := {}
var image: Image
var texture: ImageTexture
var revision := 0
# Empty map_id means the procedural fallback terrain.
var map_id := ""
var visual: Image
var visual_texture: ImageTexture
var visual_rect := Rect2()
# Topography.FirstCollidableBlockY: computed once per map, like the original.
var first_solid_y := 0.0
static var mask_cache := {}
static var procedural_cache := {}
# Single-entry cache for classic foregrounds only: speeds up repeated matches
# on the same map without retaining multiple HD maps in mobile RAM.
static var _last_visual_key := ""
static var _last_visual: Image = null
var _is_snapshot := false
var _record_undo := false
var _undo_cells := PackedInt32Array()
var _undo_native := PackedInt32Array()
var _undo_revision := 0
var _undo_first_solid_y := 0.0

func load_map(id: String, with_visual: bool = true) -> bool:
	var map: Dictionary = Maps.get_map(id)
	if map.is_empty():
		return false
	if not mask_cache.has(id):
		var source := texture_image(Maps.path(map, "mask"))
		if source == null:
			return false
		mask_cache[id] = mask_from_source(source, map)
	var cached: Dictionary = mask_cache[id]
	WIDTH = int(cached.width)
	HEIGHT = int(cached.height)
	cells = PackedByteArray(cached.cells).duplicate()
	native_cells = PackedByteArray()
	_is_snapshot = false
	_record_undo = false
	first_solid_y = find_first_solid_y()
	map_id = id
	image = null
	texture = null
	visual = null
	visual_texture = null
	visual_rect = Maps.foreground_rect(map)
	if with_visual:
		# Client foreground at density 1; craters edit this copy.
		var base_visual: Image = null
		if not Art.enabled:
			var visual_key := "%s:%s" % [id, Maps.path(map, "mask")]
			if _last_visual_key != visual_key or _last_visual == null:
				_last_visual = original_visual(map)
				_last_visual_key = visual_key if _last_visual != null else ""
			base_visual = _last_visual
		else:
			base_visual = original_visual(map)
		if base_visual != null:
			visual = base_visual.duplicate()
			visual_texture = ImageTexture.create_from_image(visual)
	revision += 1
	return true

static func texture_image(path: String) -> Image:
	if not ResourceLoader.exists(path):
		push_warning("Map resource missing: " + path)
		return null
	var resource: Texture2D = load(path)
	if resource == null:
		return null
	var result: Image = resource.get_image()
	if result == null:
		return null
	if result.is_compressed():
		result.decompress()
	result.convert(Image.FORMAT_RGBA8)
	return result

static func original_visual(map: Dictionary) -> Image:
	# The redesign covers the same alpha box with more pixels (ADR-170). The
	# collision mask never reads it.
	var fresh := Art.image(Maps.path(map, "mask"))
	if fresh != null:
		var copy: Image = fresh.duplicate()
		copy.convert(Image.FORMAT_RGBA8)
		return copy
	# The drawn foreground is the collision source itself, cropped to its alpha box.
	var source := texture_image(Maps.path(map, "mask"))
	if source == null:
		return null
	return source.get_region(map.crop)

static func mask_from_source(source: Image, map: Dictionary) -> Dictionary:
	# World is the native foreground; each cell samples its centre: alpha > 0 is solid.
	var width := source.get_width() / SCALE
	var height := source.get_height() / SCALE
	var mask := PackedByteArray()
	mask.resize(width * height)
	mask.fill(0)
	var crop: Rect2i = map.crop
	for y in range(crop.position.y / SCALE, mini(height, (crop.end.y + SCALE - 1) / SCALE)):
		for x in range(crop.position.x / SCALE, mini(width, (crop.end.x + SCALE - 1) / SCALE)):
			if source.get_pixel(x * SCALE + 1, y * SCALE + 1).a > 0.0:
				mask[y * width + x] = 1
	return {"cells": mask, "width": width, "height": height}

func generate() -> void:
	WIDTH = 640
	HEIGHT = 400
	map_id = ""
	native_cells = PackedByteArray()
	_is_snapshot = false
	_record_undo = false
	visual = null
	visual_texture = null
	if procedural_cache.is_empty():
		var base_cells := PackedByteArray()
		base_cells.resize(WIDTH * HEIGHT)
		base_cells.fill(0)
		var base_image := Image.create(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8)
		base_image.fill(Color.TRANSPARENT)
		for x in range(14, WIDTH - 14):
			var world_x := float(x * SCALE)
			var top := int((465.0 + sin(world_x * 0.009) * 22.0 + sin(world_x * 0.022) * 9.0 + 35.0 * exp(-pow((world_x - 640.0) / 180.0, 2))) / SCALE)
			var edge := minf(float(x - 14), float(WIDTH - 15 - x))
			var bottom := int(310.0 - maxf(0.0, 24.0 - edge) * 2.5 + sin(x * 0.026) * 7.0)
			for y in range(top, bottom):
				base_cells[y * WIDTH + x] = 1
				base_image.set_pixel(x, y, ground_color(x, y, top))
		var native_w := WIDTH * SCALE
		var native_h := HEIGHT * SCALE
		var base_native := PackedByteArray()
		base_native.resize(native_w * native_h)
		base_native.fill(0)
		for y in HEIGHT:
			var src_row := y * WIDTH
			var dst_row0 := (y * SCALE) * native_w
			var dst_row1 := dst_row0 + native_w
			for x in WIDTH:
				if base_cells[src_row + x] != 0:
					var dx := x * SCALE
					base_native[dst_row0 + dx] = 1
					base_native[dst_row0 + dx + 1] = 1
					base_native[dst_row1 + dx] = 1
					base_native[dst_row1 + dx + 1] = 1
		cells = base_cells
		var first_y := find_first_solid_y()
		procedural_cache = {
			"cells": base_cells,
			"native": base_native,
			"image": base_image,
			"first_solid_y": first_y,
		}
	cells = PackedByteArray(procedural_cache.cells).duplicate()
	image = procedural_cache.image.duplicate()
	texture = ImageTexture.create_from_image(image)
	first_solid_y = float(procedural_cache.first_solid_y)
	revision += 1

func ground_color(x: int, y: int, top: int) -> Color:
	var depth := y - top
	if depth < 2:
		return Color("c7e884")
	if depth < 5:
		return Color("629b54")
	if depth < 8:
		return Color("416b4a")
	var grain := float((x * 73 + y * 29 + x * y * 3) % 19) / 19.0
	var base := Color("b18b69").lerp(Color("594e53"), clampf(float(depth) / 82.0, 0.0, 1.0))
	if (x * 7 + y * 11) % 97 < 3:
		base = base.lightened(0.16)
	return base.lightened(grain * 0.045)

func find_first_solid_y() -> float:
	for y in range(HEIGHT):
		if cells.slice(y * WIDTH, (y + 1) * WIDTH).has(1):
			return float(y * SCALE)
	return float(HEIGHT * SCALE)

func world_size() -> Vector2:
	return Vector2(WIDTH * SCALE, HEIGHT * SCALE)

func void_y() -> float:
	# surface_at sentinel: no support below this column.
	return float(HEIGHT * SCALE) + 50.0

func is_void(floor_y: float) -> bool:
	return floor_y >= float(HEIGHT * SCALE)

func is_solid(point: Vector2) -> bool:
	var x := int(floor(point.x / SCALE))
	var y := int(floor(point.y / SCALE))
	if x < 0 or y < 0 or x >= WIDTH or y >= HEIGHT:
		return false
	return cells[y * WIDTH + x] != 0

func surface_at(world_x: float, from_y: float = 0.0) -> float:
	var x := int(floor(world_x / SCALE))
	if x < 0 or x >= WIDTH:
		return void_y()
	for y in range(maxi(0, int(from_y / SCALE)), HEIGHT):
		if cells[y * WIDTH + x] != 0:
			return float(y * SCALE)
	return void_y()

## FindGroundHeightAtColumn 0x4e4340: byte mask, clamp only the initial Y,
## scan to map height; invalid column/no solid returns the native sentinel.
## Match.start prepares this mask before snapshots/workers and any crater.
func native_surface_at(x: int, from_y: int) -> int:
	var width := WIDTH*SCALE
	if x < 0 or x >= width:
		return 10000
	assert(not native_cells.is_empty(),"Native mask must be prepared before CPU workers")
	for y in range(maxi(0,from_y),HEIGHT*SCALE):
		if native_cells[y*width+x] != 0:
			return y
	return 10000

func raycast(from: Vector2, to: Vector2) -> Dictionary:
	# Traverse every crossed mask cell (DDA), including short corner intersections.
	var direction := to - from
	var x := int(floor(from.x / SCALE))
	var y := int(floor(from.y / SCALE))
	var step_x := int(signf(direction.x))
	var step_y := int(signf(direction.y))
	var stride_x := float(SCALE) / absf(direction.x) if step_x != 0 else INF
	var stride_y := float(SCALE) / absf(direction.y) if step_y != 0 else INF
	var boundary_x := float((x + (1 if step_x > 0 else 0)) * SCALE)
	var boundary_y := float((y + (1 if step_y > 0 else 0)) * SCALE)
	var next_x := (boundary_x - from.x) / direction.x if step_x != 0 else INF
	var next_y := (boundary_y - from.y) / direction.y if step_y != 0 else INF
	var fraction := 0.0
	var maximum := int(ceil(absf(direction.x) / SCALE) + ceil(absf(direction.y) / SCALE)) + 4
	for iteration in range(maximum):
		if x >= 0 and y >= 0 and x < WIDTH and y < HEIGHT and cells[y * WIDTH + x] != 0:
			return {"position": from + direction * fraction, "fraction": fraction}
		if next_x == INF and next_y == INF:
			break
		if next_x < next_y:
			fraction = next_x
			x += step_x
			next_x += stride_x
		elif next_y < next_x:
			fraction = next_y
			y += step_y
			next_y += stride_y
		else:
			fraction = next_x
			x += step_x
			y += step_y
			next_x += stride_x
			next_y += stride_y
		if fraction > 1.0:
			break
	return {}

func collision_copy():
	# Prediction owns its mask; no image/GPU resources or live state are shared.
	var copy = get_script().new()
	copy.WIDTH = WIDTH
	copy.HEIGHT = HEIGHT
	copy.cells = cells.duplicate()
	copy.native_cells = native_cells.duplicate()
	copy.first_solid_y = first_solid_y
	copy.revision = revision
	copy.map_id = map_id
	copy._is_snapshot = true
	return copy

## Records only the bytes carved during one synchronous prediction pass on a
## private snapshot so CPU grid search avoids copying megabytes per cell.
func begin_undo() -> void:
	_record_undo = true
	_undo_cells.clear()
	_undo_native.clear()
	_undo_revision = revision
	_undo_first_solid_y = first_solid_y

func rollback_undo() -> void:
	if not _record_undo:
		return
	var i := _undo_cells.size() - 2
	while i >= 0:
		cells[_undo_cells[i]] = _undo_cells[i + 1]
		i -= 2
	i = _undo_native.size() - 2
	while i >= 0:
		native_cells[_undo_native[i]] = _undo_native[i + 1]
		i -= 2
	_undo_cells.clear()
	_undo_native.clear()
	revision = _undo_revision
	first_solid_y = _undo_first_solid_y
	_record_undo = false

func enable_native() -> void:
	if not native_cells.is_empty():
		return
	var width := WIDTH*SCALE
	var height := HEIGHT*SCALE
	if not map_id.is_empty():
		if not native_cache.has(map_id):
			var source := texture_image(Maps.path(Maps.get_map(map_id), "mask"))
			var pixels := source.get_data()
			var mask := PackedByteArray()
			mask.resize(width*height)
			for index in mask.size():
				mask[index] = 1 if pixels[index*4+3]>0 else 0
			native_cache[map_id] = mask
		native_cells = PackedByteArray(native_cache[map_id]).duplicate()
		# Enabled at Match.start, before any crater; keep odd source pixels even
		# when the corresponding coarse cell sampled a transparent centre.
	elif WIDTH == 640 and HEIGHT == 400 and not procedural_cache.is_empty() and cells == procedural_cache.cells:
		native_cells = PackedByteArray(procedural_cache.native).duplicate()
	elif not cells.has(1):
		native_cells.resize(width * height)
		native_cells.fill(0)
	else:
		# Procedural fixtures have no source raster: expand their explicit cells.
		native_cells.resize(width * height)
		native_cells.fill(0)
		for y in HEIGHT:
			var src_row := y * WIDTH
			var dst_row0 := (y * SCALE) * width
			var dst_row1 := dst_row0 + width
			for x in WIDTH:
				var value := cells[src_row + x]
				if value != 0:
					var dx := x * SCALE
					native_cells[dst_row0 + dx] = value
					native_cells[dst_row0 + dx + 1] = value
					native_cells[dst_row1 + dx] = value
					native_cells[dst_row1 + dx + 1] = value

func _clear_native_cell(x: int, y: int) -> void:
	if native_cells.is_empty():
		return
	var row_width := WIDTH * SCALE
	for dy in SCALE:
		var base := (y * SCALE + dy) * row_width + x * SCALE
		for dx in SCALE:
			var at: int = base + dx
			var prev: int = native_cells[at]
			if prev != 0:
				if _record_undo:
					_undo_native.append(at)
					_undo_native.append(prev)
				native_cells[at] = 0

func native_solid(point: Vector2i) -> bool:
	var width := WIDTH*SCALE
	if point.x<0 or point.y<0 or point.x>=width or point.y>=HEIGHT*SCALE:
		return false
	assert(not native_cells.is_empty(),"Native mask must be prepared before CPU workers")
	return native_cells[point.y*width+point.x]!=0

## Masks of another computer (REQ-LAN-4). Repaints only the pixels that differ.
func replace_masks(next_cells: PackedByteArray, next_native: PackedByteArray) -> void:
	var width := WIDTH*SCALE
	var original: Image = original_visual(Maps.get_map(map_id)) if visual != null else null
	for y in HEIGHT*SCALE:
		var row := next_native.slice(y*width,(y+1)*width)
		var old := native_cells.slice(y*width,(y+1)*width)
		if visual == null or row == old:
			continue
		var density := float(visual.get_width())/visual_rect.size.x
		for x in width:
			if row[x] == old[x]:
				continue
			var from := Vector2i(((Vector2(x,y)-visual_rect.position)*density).floor())
			var to := Vector2i(((Vector2(x+1,y+1)-visual_rect.position)*density).ceil())
			var box := Rect2i(from,to-from).intersection(Rect2i(Vector2i.ZERO,visual.get_size()))
			if not box.has_area():
				continue
			if row[x] == 0:
				visual.fill_rect(box,Color.TRANSPARENT)
			else:
				visual.blit_rect(original,box,box.position)
	if image != null:
		for index in next_cells.size():
			if next_cells[index] == 0 and cells[index] != 0:
				image.set_pixel(index%WIDTH,index/WIDTH,Color.TRANSPARENT)
		texture.update(image)
	cells = next_cells
	native_cells = next_native
	revision += 1
	if visual_texture != null:
		visual_texture.update(visual)

func carve_native(spans: Array[Vector3i]) -> int:
	var removed := 0
	var width := WIDTH*SCALE
	var changed := {}
	for span in spans:
		if span.x<0 or span.x>=HEIGHT*SCALE:
			continue
		var left := maxi(0,span.y)
		var right := mini(width,span.z)
		var row_offset: int = span.x * width
		for x in range(left,right):
			var at: int = row_offset + x
			var prev: int = native_cells[at]
			if prev != 0:
				removed += prev
				if _record_undo:
					_undo_native.append(at)
					_undo_native.append(prev)
				native_cells[at] = 0
			changed[Vector2i(x/SCALE,span.x/SCALE)] = true
		if visual!=null and not _record_undo:
			var density := float(visual.get_width())/visual_rect.size.x
			var y0 := maxi(0,int(floor((span.x-visual_rect.position.y)*density)))
			var y1 := mini(visual.get_height(),int(ceil((span.x+1-visual_rect.position.y)*density)))
			var x0 := maxi(0,int(floor((left-visual_rect.position.x)*density)))
			var x1 := mini(visual.get_width(),int(ceil((right-visual_rect.position.x)*density)))
			if x1>x0 and y1>y0:
				visual.fill_rect(Rect2i(x0,y0,x1-x0,y1-y0),Color.TRANSPARENT)
	for cell in changed:
		var cell_pos: Vector2i = cell
		var cell_at: int = cell_pos.y * WIDTH + cell_pos.x
		var prev_cell: int = cells[cell_at]
		var next_val: int = native_cells[(cell_pos.y * SCALE + 1) * width + cell_pos.x * SCALE + 1]
		if _record_undo and prev_cell != next_val:
			_undo_cells.append(cell_at)
			_undo_cells.append(prev_cell)
		cells[cell_at] = next_val
		if image!=null and not _record_undo and cells[cell_at]==0:
			image.set_pixel(cell_pos.x, cell_pos.y, Color.TRANSPARENT)
	revision += 1
	if not _record_undo:
		if visual_texture!=null:
			visual_texture.update(visual)
		if texture!=null:
			texture.update(image)
	# Presentation events retain their existing2×2-cell particle unit.
	return removed/(SCALE*SCALE)

func carve(center: Vector2, radius: float) -> int:
	var left := maxi(0, int((center.x - radius) / SCALE) - 1)
	var right := mini(WIDTH - 1, int((center.x + radius) / SCALE) + 1)
	var top := maxi(0, int((center.y - radius) / SCALE) - 1)
	var bottom := mini(HEIGHT - 1, int((center.y + radius) / SCALE) + 1)
	# Removed cells feed the ground particles (Projectile.cs: removed pixels / 32).
	var removed := 0
	var radius_sq := radius * radius
	for y in range(top, bottom + 1):
		var row_offset: int = y * WIDTH
		var wy := float(y * SCALE)
		for x in range(left, right + 1):
			if Vector2(x * SCALE, wy).distance_squared_to(center) <= radius_sq:
				var at: int = row_offset + x
				var prev: int = cells[at]
				if prev != 0:
					removed += prev
					if _record_undo:
						_undo_cells.append(at)
						_undo_cells.append(prev)
					cells[at] = 0
				_clear_native_cell(x,y)
				if image != null and not _record_undo:
					image.set_pixel(x, y, Color.TRANSPARENT)
	revision += 1
	if _record_undo:
		return removed
	if visual != null:
		carve_visual(center, radius)
	if image == null:
		return removed
	# Dress the new crater lip without changing the collision mask.
	for x in range(left, right + 1):
		for y in range(maxi(1, top - 3), mini(HEIGHT - 1, bottom + 4)):
			if cells[y * WIDTH + x] != 0 and cells[(y - 1) * WIDTH + x] == 0:
				image.set_pixel(x, y, Color("d8b28b"))
	texture.update(image)
	return removed

func carve_visual(center: Vector2, radius: float) -> void:
	# Same erosion in HD pixels: open the crater, darken the surrounding ring.
	var density := float(visual.get_width()) / visual_rect.size.x
	var local := (center - visual_rect.position) * density
	var hole := radius * density
	var ring := (radius + BLACKMASK_RADIUS) * density
	var left := maxi(0, int(local.x - ring))
	var right := mini(visual.get_width() - 1, int(local.x + ring) + 1)
	var top := maxi(0, int(local.y - ring))
	var bottom := mini(visual.get_height() - 1, int(local.y + ring) + 1)
	if left > right or top > bottom:
		return
	for y in range(top, bottom + 1):
		for x in range(left, right + 1):
			var distance := Vector2(x + 0.5, y + 0.5).distance_squared_to(local)
			if distance > ring * ring:
				continue
			var color := visual.get_pixel(x, y)
			if color.a <= 0.0:
				continue
			if distance <= hole * hole:
				visual.set_pixel(x, y, Color(0, 0, 0, 0))
			else:
				visual.set_pixel(x, y, Color(color.r * BLACKMASK_FACTOR, color.g * BLACKMASK_FACTOR, color.b * BLACKMASK_FACTOR, color.a))
	visual_texture.update(visual)
