extends "res://scripts/mobile_sprite.gd"
## Original Nak frames from the Thor's Hammer client (tank3.img/tank3.epa),
## extracted by scripts/import_nak_assets.py; see docs/sdd/NAK_0_15.md.
## OpenBound has no Nak class, so the state names map like its MobileFlipbook
## does for Bigfoot/Mage: normal, move, bfire*, fire*, fdamage/bdamage, drop...

const CELL := Vector2(74, 57)
# Hotspot origin of every frame; RiderPivot.json is measured from this point.
const PIVOT := Vector2(37, 50)
const SEQUENCES := {
	"idle": [0, 19, 20.0, true],
	"idle_low": [38, 57, 18.0, true],
	"moving": [20, 37, 17.0, true],
	"moving_low": [58, 79, 17.0, true],
	"charging_0": [193, 202, 19.0, true],
	"charging_1": [243, 250, 19.0, true],
	"charging_2": [374, 381, 14.0, true],
	"recoil_0": [98, 112, 19.0, false],
	"recoil_1": [291, 300, 19.0, false],
	"recoil_2": [382, 391, 20.0, false],
	"hurt": [324, 348, 24.0, false], "hurt_2": [349, 373, 24.0, false],
	"shock": [113, 132, 19.0, false], "falling": [153, 172, 18.0, false],
	"unable": [80, 97, 19.0, true],
	"using_item": [203, 222, 19.0, false],
	"destroyed": [173, 192, 19.0, false]
}
# emotion1: the bubble-gum bubble of the idle Nak, every BUBBLE_PERIOD seconds.
const BUBBLE := [301, 320, 20.0]
const BUBBLE_PERIOD := 6.0
const SHOT_FPS := 20.0
const LEGACY := "res://assets/openbound/nak"
const FOLDER := "res://assets/classic/mobiles/nak"
const NativeBallistics = preload("res://scripts/classic_ballistics.gd")
const BetaArt = preload("res://scripts/mobile_beta_art.gd")
const IceEffects = preload("res://scripts/ice_effects.gd")

var meta: Dictionary = {}
var bullets: Array = []
var lights: Array = []
# Shots and explosions of the optional redesign (ADR-HD-BETA): the previous
# textures while it is on, and the pixels per native pixel of each sheet.
var beta_shots: Dictionary = {}
var sheet_density: Dictionary = {}
# The body and the hull light it replaced, while the redesign is on.
var beta := false
var original_body: Dictionary = {}
# bullet3nl/sl are light layers: 0x458690 publishes them to BulletTexture2, which
# 0x4c3020 draws SRCALPHA/ONE after the BulletTexture1 bodies (ADR-154).
var glow = preload("res://scripts/additive_sprite_art.gd").new()
# tank3l.img is the hull light: the T2 charge (bfire2) holds a dark ball whose
# electric glow lives only in this layer. Additive over the body, per view, as
# the Grub tank13l (ADR-150); frames 382..391 (sfire) have no light.
var hull_glow = preload("res://scripts/additive_sprite_art.gd").new()
var hull_light: Texture2D
var hull_view := 0

func _init() -> void:
	# Shared 60 hull (as ClassicSprite): one client pixel per world pixel.
	configure(FOLDER, CELL, PIVOT, SEQUENCES, 60.0, 53.0, "", LEGACY)
	meta = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "/frames.json"))
	load_shot_assets(FOLDER, LEGACY)
	for name in ["Bullet1", "Bullet2", "Bullet3"]:
		bullets.append(pixel_texture(load(FOLDER + "/%s.png" % name)))
	for name in ["Bullet1Light", "Bullet2Light"]:
		lights.append(pixel_texture(load(FOLDER + "/%s.png" % name)))
	if ResourceLoader.exists(FOLDER + "/CharacterSpritesheetLight.png"):
		hull_light = pixel_texture(load(FOLDER + "/CharacterSpritesheetLight.png"))

## Same contract as ClassicSprite.set_beta: swaps the body and its hull light, or
## gives back the exact resources they replaced. The light is empty in the idle.
func set_beta(enabled: bool, idle_only: bool = false) -> void:
	if enabled == beta and (not enabled or idle_only != sheet_frames.is_empty()):
		return
	if beta:
		texture = original_body.texture
		paint_texture = original_body.paint
		density = original_body.density
		hull_light = original_body.light
		sheet_density.erase(BetaArt.LIGHT)
		sheet_frames = PackedInt32Array()
		original_body = {}
		beta = false
	if not enabled:
		return
	var art := str(preload("res://scripts/mobile_looks.gd").by_kind("nak").beta)
	if not BetaArt.has_body(art):
		return
	var idle := BetaArt.load_idle(art, "nak", FOLDER) if idle_only else {}
	var sheet_texture: Texture2D = idle.get("texture") if idle_only else BetaArt.load_sheet(art, "nak", FOLDER, body_meta(), load(FOLDER + "/" + BetaArt.ATLAS))
	if sheet_texture == null:
		return
	original_body = {"texture": texture, "paint": paint_texture, "density": density, "light": hull_light}
	texture = sheet_texture
	paint_texture = BetaArt.canvas(sheet_texture)
	density = BetaArt.DENSITY
	sheet_frames = idle.get("frames", PackedInt32Array())
	var light := BetaArt.load_light(art, "nak", FOLDER, meta) if not idle_only else null
	if light != null:
		hull_light = BetaArt.canvas(light)
		sheet_density[BetaArt.LIGHT] = BetaArt.DENSITY
	beta = true

## frames.json of the Nak lists only shots; the body cell lives in this script.
static func body_meta() -> Dictionary:
	return {"cell": [CELL.x, CELL.y]}

## Same contract as ClassicSprite: the scene asks only for the mobiles in the
## battle, and turning it off restores each previous texture.
func set_beta_shots(enabled: bool) -> void:
	if enabled != beta_shots.is_empty():
		return
	if not enabled:
		for name in beta_shots:
			_set_sheet_texture(name, beta_shots[name])
			sheet_density.erase(name)
		beta_shots = {}
		return
	var sheets := BetaArt.load_shots(str(preload("res://scripts/mobile_looks.gd").by_kind("nak").beta), "nak", FOLDER, meta)
	for name in sheets:
		beta_shots[name] = _optional_cached(name)
		_set_sheet_texture(name, BetaArt.canvas(sheets[name]))
		sheet_density[name] = BetaArt.DENSITY

## Shot, light or explosion list that draws the sheet: "Bullet2Light.png" is lights[1].
func _sheet_list(name: String) -> Array:
	return effects if name.begins_with("Flame") else (lights if name.contains("Light") else bullets)

func _sheet_slot(name: String) -> int:
	return int(name.trim_prefix("Flame").trim_prefix("Bullet").left(1)) - 1

func _optional_cached(name: String) -> CanvasTexture:
	return _sheet_list(name)[_sheet_slot(name)]

func _set_sheet_texture(name: String, art: CanvasTexture) -> void:
	_sheet_list(name)[_sheet_slot(name)] = art

func rider_offset(frame: int) -> Vector2:
	return super.rider_offset(frame) + RIDER_ORIGIN

func frame_index(pose: String, age: float, weapon: int, low_health: bool) -> int:
	if pose == "ice":
		var source := IceEffects.pose(3)
		return preload("res://scripts/classic_shot_timing.gd").frame(source.frames,source.durations,age,false)
	if pose == "idle" and not low_health:
		var cycle := fmod(maxf(age, 0.0), BUBBLE_PERIOD)
		var start := BUBBLE_PERIOD - float(BUBBLE[1] - BUBBLE[0] + 1) / float(BUBBLE[2])
		if cycle >= start:
			return mini(int(BUBBLE[0]) + int(floor((cycle - start) * float(BUBBLE[2]))), int(BUBBLE[1]))
	return super.frame_index(pose, age, weapon, low_health)

## The Nak fires from its tail: the original aims 130–170° from the way the
## head looks, so the art is mirrored against the aiming side.
func draw(view: Node2D, request) -> void:
	var mirrored = request.mirrored()
	super.draw(view, mirrored)
	draw_hull_glow(view, mirrored)

func begin_hull_glow(view: Node2D) -> void:
	hull_glow.begin(view)
	hull_view = view.get_instance_id()

func clear_hull_glow() -> void:
	hull_glow.clear()
	hull_view = 0

## Light cell of `frame` placed on the body's hotspot (MobileSprite.draw geometry).
func hull_light_layer(request) -> Dictionary:
	var info := sheet("CharacterSpritesheetLight.png")
	if hull_light == null or request.frame < 0 or request.frame >= int(info.frames):
		return {}
	var amount: float = request.width / hull_width
	var ground: float = 24.0 if request.width < 150.0 else request.width * 0.23
	var hotspot := Vector2(0.0, ground - (contact_y - pivot.y) * amount)
	var parts := cell_frame("CharacterSpritesheetLight.png", request.frame)
	return {"source": parts[0], "target": Rect2(hotspot + parts[1].position * amount, parts[1].size * amount),
		"transform": Transform2D(request.rotation, Vector2(-request.facing, 1), 0.0, request.pos)}

func draw_hull_glow(view: Node2D, request) -> void:
	if hull_view != view.get_instance_id():
		return
	var layer := hull_light_layer(request)
	if not layer.is_empty():
		hull_glow.draw(view, hull_light, layer.target, layer.source, layer.transform, request.color)

func sheet(name: String) -> Dictionary:
	return meta.sheets[name]

## Region of frame `index` and its hotspot-relative rectangle.
func cell_frame(name: String, index: int) -> Array:
	var info := sheet(name)
	var cell := Vector2(info.cell[0], info.cell[1])
	var columns := int(info.columns)
	var texels := float(sheet_density.get(name, 1.0))
	var source := Rect2(Vector2(index % columns, int(index / columns)) * cell * texels, cell * texels)
	return [source, Rect2(-Vector2(info.origin[0], info.origin[1]), cell)]

func begin_projectiles(view: Node2D) -> void:
	glow.begin(view)

func clear_projectiles() -> void:
	glow.clear()

func draw_projectile(view: Node2D, projectile: Dictionary, weapon: int, offset: Vector2 = Vector2.ZERO) -> void:
	if not projectile.get("launched", true):
		return
	var position: Vector2 = projectile.get("hit_pos", projectile.pos) + offset
	if weapon == 2:
		var layer := ss_layer(projectile, position)
		glow.draw(view, bullets[2], layer.target, layer.source, layer.transform)
	else:
		# 0x458690 publishes the heading with the cells; the render turns them.
		var turn := Transform2D(Vector2(projectile.velocity).angle(), position)
		for layer in shell_layers(projectile, weapon, position):
			if layer.additive:
				glow.draw(view, layer.texture, layer.target, layer.source, turn)
			else:
				view.draw_set_transform_matrix(turn)
				view.draw_texture_rect_region(layer.texture, layer.target, layer.source)
	view.draw_set_transform(Vector2.ZERO)

## SuperShot_Bullet3 (vtable 0x556284) publishes through 0x488880: the cell turns
## with the heading and mirrors vertically while 90 < heading < 270. The archive
## has no bullet3p.img, only the light bullet3pl, so the mini Nak is added
## (BulletTexture2, SRCALPHA/ONE) and never alpha blended.
func ss_layer(projectile: Dictionary, position: Vector2) -> Dictionary:
	var info := sheet("Bullet3.png")
	var parts := cell_frame("Bullet3.png", int(float(projectile.age) * SHOT_FPS) % int(info.frames))
	var heading := NativeBallistics.velocity_angle(projectile.fp_velocity) if projectile.has("fp_velocity") else int(round(-rad_to_deg(Vector2(projectile.velocity).angle())))
	var mirror := heading > 90 and heading < 270
	return {"source": parts[0], "target": parts[1], "mirror": mirror,
		"transform": Transform2D(Vector2(projectile.velocity).angle(), Vector2(1, -1) if mirror else Vector2.ONE, 0.0, position)}

## S1/S2 cells in draw order: the alpha body, then its light added on top.
func shell_layers(projectile: Dictionary, weapon: int, position: Vector2) -> Array:
	var name := "Bullet%d" % (weapon + 1)
	# bullet3s: "normal" in the air, "special" once buried (SimulateShot2_Bullet3).
	var state := "special" if bool(projectile.get("underground", false)) else "normal"
	var frames: Array = sheet(name + ".png").states.get(state, [0])
	var index := int(frames[int(float(projectile.age) * SHOT_FPS) % frames.size()])
	var body := cell_frame(name + ".png", index)
	var light := cell_frame(name + "Light.png", index)
	return [{"texture": bullets[weapon], "source": body[0], "target": body[1], "additive": false, "at": position},
		{"texture": lights[weapon], "source": light[0], "target": light[1], "additive": true, "at": position}]

## Nak explosions are irregular client sheets: frame count from frames.json.
func effect_capacity(weapon: int) -> int:
	return int(sheet("Flame%d.png" % (weapon + 1)).frames)

func draw_effect(view: Node2D, effect: Dictionary, offset: Vector2 = Vector2.ZERO) -> void:
	var weapon: int = effect.weapon
	var frame := int(float(effect.age) * EFFECT_FPS)
	if frame >= effect_capacity(weapon):
		return
	var parts := cell_frame("Flame%d.png" % (weapon + 1), frame)
	view.draw_set_transform(Vector2(effect.pos) + offset)
	view.draw_texture_rect_region(effects[weapon], parts[1], parts[0])
	view.draw_set_transform(Vector2.ZERO)
