extends RefCounted
const I18n = preload("res://scripts/i18n.gd")
## Battle HUD: native Thor's Hammer header/footer (HUD_CLIENT_LAYOUT.md).
## World overlays keep their existing contracts; presentation only.
## Presentation only: reads match.gd state and events, never decides combat.
## Native800px bands use uniform K=1.6 on the port's800×500 stage;
## Missing native equivalents keep preserved 1x sprites; no GPT HUD is active.

const Match = preload("res://scripts/match.gd")
const Mobiles = preload("res://scripts/mobiles.gd")
const Ranks = preload("res://scripts/classic_ranks.gd")
const JewelArt = preload("res://scripts/jewel_art.gd")

const Layout = preload("res://scripts/battle_hud_layout.gd")
const K := Layout.K
const BAR_CENTER := Vector2(400,478)  # native footer centre after shorter world fit
const COMPASS_CENTER := Vector2(400,71)  # native wind centre, below header
const TEAM_BLUE := Color8(98, 149, 230)
const TEAM_RED := Color8(246, 161, 98)
const HEALTH_GREEN := Color8(99, 182, 74)
const HEALTH_BLUE := Color8(33, 56, 198)
const HEALTH_BLACK := Color8(41, 44, 41)
const HEALTH_RED := Color8(198, 20, 0)
const CROSSHAIR_FADE := Color(0.6, 0.6, 0.6, 0.6)
const CROSSHAIR_INTRO := 0.25
const POINTER_OFFSET := 29.0
const MAX_WIND := 26.0
const TURN_TIME := 30
# Button.cs presets: frame index of normal, hover, clicked, disabled, activated.
const SHOT_FRAMES := [[0, 1, 2, 3, 4], [5, 6, 7, 8, 9], [10, 11, 12, 13, 14]]
const SHOT_OFFSETS := [Vector2(-376.5, 1), Vector2(-335.5, 1), Vector2(-294.5, 1)]
# SpriteNumericField presets: glyph size and where digit d / minus sit.
const Art = preload("res://scripts/design/art.gd")
const FONTS := {
	"current_angle": {"file": "FontCurrentAngle.png", "size": Vector2(15, 15)},
	"previous_angle": {"file": "FontPreviousAngle.png", "size": Vector2(10, 8)},
	"gold": {"file": "FontGold.png", "size": Vector2(15, 15)},
	"delay": {"file": "FontDelay.png", "size": Vector2(8, 9)},
	"damage": {"file": "FontDamage.png", "size": Vector2(14, 19), "minus_first": true},
	"crosshair": {"file": "FontCrosshairAngle.png", "size": Vector2(10, 12)},
	"wind": {"file": "FontWindCompass.png", "size": Vector2(13, 19)},
	"timer": {"file": "FontTurnTimer.png", "size": Vector2(66, 82), "columns": 5},
	"blue_turn": {"file": "FontBlueTurnCounter.png", "size": Vector2(13, 17)},
	"red_turn": {"file": "FontRedTurnCounter.png", "size": Vector2(13, 17)},
}
const ICON_INDEX := {"force": 0, "tornado": 1, "electricity": 2, "wind": 3, "thor": 4, "protection": 5, "ignorance": 6, "weakness": 7, "mirror": 8, "random": 9}

const ClientHudAssets = preload("res://scripts/client_hud_assets.gd")
var client_assets := ClientHudAssets.new()
var textures := {}
var originals := {}
## Weakness, mirror and random exist only in the inherited sheet.
var port_icons: Texture2D
# Canvas draw commands retain RIDs only; keep atlas resources across redraws.
var rank_icons := {}
var clock_sound: AudioStream
var font: Font
# Crosshair intro (Crosshair.PlayAnimation), compass animation, timer, floats.
var crosshair_age := 99.0
var compass_rotation := PI * 1.5
var compass_spin := 0.0
var yellow_alpha := 0.0
var red_alpha := 0.0
var yellow_target := 0.0
var red_target := 0.0
var shown_wind := 0
var last_second := -1
var floats: Array = []
# "HUD ampliado" (ADR-179): age of the player's turn for the "SUA VEZ" notice.
const NOTICE_TIME := 1.6
const LAST_SECONDS := 5.0
var notice_age := 99.0
var selector_x := -160.0
var move_active := false
var move_expanded := true
var previous_power := -1.0
var previous_angle := -1
var weather_slide := 0.0
var weather_shown: Array = []
var weather_previous := ""
var jewel_art = JewelArt.new()

func _init() -> void:
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Noto Sans", "Trebuchet MS", "Avenir Next"])
	font.font_weight = 700
	var names := ["ActionBar.png", "StrenghtMetter.png", "MovementMetter.png", "PreviousShootingStrenghtPointer.png",
		"ShotStrenghtSelector.png", "SelectedPlayerTurnBG.png", "TurnCounterBalloon.png", "WeatherFrame.png",
		"CompassBackground.png", "CompassForeground.png", "CompassWhiteArrow.png", "CompassYellowArrow.png",
		"CompassRedArrow.png", "HealthBarFrame.png", "CrosshairFrame.png", "CrosshairPointer.png",
		"ShotSelector.png", "Options.png", "SkipTurn.png", "WeatherIcons.png"]
	for font_spec in FONTS.values():
		names.append(font_spec.file)
	for vehicle_id in Match.PLAYABLE_VEHICLES:
		var mob: String = Match.VEHICLES[vehicle_id].name
		for shot in ["S1", "S2", "SS"]:
			for side in ["Ally", "Enemy"]:
				names.append("Crosshair%s%s%s.png" % [mob, shot, side])
	for name in names:
		var original_path: String = "res://assets/openbound/weather/WeatherIcons.png" if name == "WeatherIcons.png" else "res://assets/openbound/hud/" + name
		var original: Texture2D = load(original_path)
		originals[name] = original
		var client: Texture2D = client_assets.texture(name)
		textures[name] = client if client != null else Art.texture(original_path, original)
	port_icons = Art.texture("res://assets/openbound/weather/WeatherIcons.png", originals["WeatherIcons.png"])
	clock_sound = load("res://assets/openbound/hud/ClockSecond.mp3")

## Screen position of a HUD.cs offset (relative to the action bar centre).
static func bar_point(offset: Vector2) -> Vector2:
	return Layout.point(offset)

func density(name: String) -> float:
	# A texture that failed to load (e.g. missing import cache) keeps the original scale.
	if textures.get(name) == null or originals.get(name) == null or int(originals[name].get_width()) == 0:
		return 1.0
	return float(textures[name].get_width()) / float(originals[name].get_width())

func original_size(name: String) -> Vector2:
	return Vector2(originals[name].get_size())

func blit(view: CanvasItem, name: String, source: Rect2, dest: Rect2, color: Color = Color.WHITE) -> void:
	var d := density(name)
	view.draw_texture_rect_region(textures[name], dest, Rect2(source.position * d, source.size * d), color)

## Sprite with the default OpenBound pivot (centre) at a screen/world point.
func sprite(view: CanvasItem, name: String, center: Vector2, scale: float, source: Rect2 = Rect2(), color: Color = Color.WHITE) -> void:
	var src := source if source.size != Vector2.ZERO else Rect2(Vector2.ZERO, original_size(name))
	blit(view, name, src, Rect2(center - src.size * scale * 0.5, src.size * scale), color)

func atlas(name: String, source: Rect2) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = client_assets.texture(name) if name.begins_with("Native") else textures[name]
	var d := 1.0 if name.begins_with("Native") else density(name)
	texture.region = Rect2(source.position * d, source.size * d)
	return texture

func reset(model) -> void:
	floats.clear()
	move_active = false
	move_expanded = true
	crosshair_age = 99.0
	notice_age = 99.0
	selector_x = -160.0
	previous_power = -1.0
	previous_angle = -1
	last_second = -1
	weather_shown = []
	weather_slide = 0.0
	weather_previous = ""
	compass_rotation = PI * 1.5
	shown_wind = -1
	sync_weather(model)

# ---------------------------------------------------------------- buttons

## TextureButton with the Button.cs state rectangles (normal, hover, clicked, disabled).
func make_button(parent: Node, kind: String, index: int = 0) -> TextureButton:
	var button := TextureButton.new()
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_SCALE
	button.focus_mode = Control.FOCUS_NONE
	var box := Layout.button_rect(kind,index)
	button.size = box.size
	button.position = box.position
	button.set_meta("kind", kind)
	button.set_meta("index", index)
	style_button(button, false)
	parent.add_child(button)
	return button

func style_button(button: TextureButton, activated: bool) -> void:
	var kind: String = button.get_meta("kind")
	var frames: Array
	var name: String
	var size: Vector2
	if kind == "shot":
		var shot: int = button.get_meta("index")
		frames = [0,1,2,3,4]
		name = "NativeShot%d.png" % (shot+1)
		size = Vector2(35,34)
		if not client_assets.has(name):
			name = "ShotSelector.png"
			frames = SHOT_FRAMES[shot]
			size = Vector2(37,37)
	else:
		frames = [0,1,2,3,3]
		name = "NativeOptions.png" if kind == "options" else "NativeSkip.png"
		size = Vector2(40,30)
		if not client_assets.has(name):
			name = "Options.png" if kind == "options" else "SkipTurn.png"
			size = Vector2(60,23)
	var region := func(frame: int) -> AtlasTexture: return atlas(name, Rect2(Vector2(frame * size.x, 0), size))
	# An activated button keeps its activated face on hover (Button.ChangeButtonState).
	button.texture_normal = region.call(frames[4] if activated else frames[0])
	button.texture_hover = region.call(frames[4] if activated else frames[1])
	button.texture_pressed = region.call(frames[2])
	button.texture_disabled = region.call(frames[3])
	button.set_meta("activated", activated)

# ---------------------------------------------------------------- numbers

## SpriteNumericField: glyph advance is width − 2; anchor left/right/middle.
func number_width(kind: String, value: int, digits: int = 1) -> float:
	return (FONTS[kind].size.x - 2.0) * digit_text(value, digits).length()

func digit_text(value: int, digits: int) -> String:
	var text := str(absi(value)).pad_zeros(digits)
	return ("-" if value < 0 else "") + text

func draw_number(view: CanvasItem, kind: String, value: int, position: Vector2, anchor: String, scale: float, digits: int = 1, color: Color = Color.WHITE, row: int = 0) -> void:
	var spec: Dictionary = FONTS[kind]
	var glyph: Vector2 = spec.size
	var text := digit_text(value, digits)
	var advance := (glyph.x - 2.0) * scale
	var start := position.x
	if anchor == "right":
		start -= advance * text.length()
	elif anchor == "middle":
		start -= advance * text.length() * 0.5
	for i in range(text.length()):
		var character := text[i]
		var cell := 10 if character == "-" else int(character)
		if spec.get("minus_first", false):
			cell = 0 if character == "-" else int(character) + 1
		var source := Rect2(Vector2(cell * glyph.x, row * glyph.y), glyph)
		if spec.has("columns"):
			source = Rect2(Vector2((cell % 5) * glyph.x, (cell / 5) * glyph.y), glyph)
		blit(view, spec.file, source, Rect2(Vector2(start + advance * i, position.y), glyph * scale), color)

# ---------------------------------------------------------------- events/tick

func react(event: Dictionary, model) -> void:
	match event.type:
		"turn":
			if event.actor == model.seat:
				crosshair_age = 0.0
				notice_age = 0.0
		"damage", "shield_damage":
			add_damage(event.actor, int(event.amount), model)

func add_damage(actor: int, amount: int, model) -> void:
	# FloatingTextHandler.AddDamage: one counter per actor accumulates hits.
	for entry in floats:
		if entry.actor == actor:
			entry.target -= amount
			entry.life = 3.0
			entry.step = (entry.target - entry.value) / 20.0
			return
	var start: float = Vector2(model.actors[actor].pos).y - 15.0
	floats.append({"actor": actor, "value": 0.0, "target": float(-amount), "step": float(-amount) / 20.0, "life": 3.0, "age": 0.0, "tick": 0.0, "y": start, "x": Vector2(model.actors[actor].pos).x})

func tick(delta: float, model, sound) -> void:
	crosshair_age += delta
	notice_age += delta
	# WindCompass.UpdateCompassRotationAnimation / UpdateYRotatingAnimation.
	var force: float = model.weather.wind_force if model.weather != null else 0.0
	if int(force) != shown_wind:
		shown_wind = int(force)
		var half := MAX_WIND * 0.5
		yellow_target = 1.0 - absf(force - half) / half
		red_target = 1.0 - yellow_target if force > half else 0.0
	var goal: float = model.weather.wind_vector().angle() if model.weather != null and force > 0.0 else compass_rotation
	var difference := wrapf(goal - compass_rotation, -PI, PI)
	var turn := delta * (1.0 + force * 5.0 / MAX_WIND)
	compass_rotation = goal if absf(difference) <= turn else compass_rotation + signf(difference) * turn
	compass_spin = fmod(compass_spin + delta * (0.5 + force * 5.0 / MAX_WIND), TAU)
	yellow_alpha = move_toward(yellow_alpha, yellow_target, delta)
	red_alpha = move_toward(red_alpha, red_target, delta)
	# Floating damage counts up like CurrencySpriteFont (20 steps of 0.05 s).
	for i in range(floats.size() - 1, -1, -1):
		var entry: Dictionary = floats[i]
		entry.age += delta
		entry.life -= delta
		entry.tick += delta
		while entry.tick >= 0.05 and entry.value != entry.target:
			entry.tick -= 0.05
			entry.value += entry.step
			if absf(entry.value) > absf(entry.target):
				entry.value = entry.target
		if entry.life <= 0.0:
			floats.remove_at(i)
	weather_slide = maxf(0.0, weather_slide - delta * 24.0 / 0.5)
	sync_weather(model)
	# HUD.UpdateTimer: ClockSecond every second of the player's turn, last 10 s of others.
	var seconds := display_seconds(model)
	if seconds != last_second:
		if last_second >= 0 and seconds >= 0 and sound != null and (model.active == model.seat or seconds < 10):
			var pitch := clampf((float(last_second - 1) / TURN_TIME - 0.5) * 2.0, -1.0, 1.0)
			sound.play("clock", clock_sound, pow(2.0, pitch))
		last_second = seconds

func display_seconds(model) -> int:
	if model.phase != Match.PHASE_AIM:
		return -1
	return clampi(int(model.turn_time + 0.9), 0, TURN_TIME)

func sync_weather(model) -> void:
	if model.weather == null:
		return
	var types: Array = []
	for entry in model.weather.queue:
		types.append(str(entry.type))
	if types == weather_shown:
		return
	if not weather_shown.is_empty() and types.size() > 0 and weather_shown.size() > 1 and types[0] == weather_shown[1]:
		weather_previous = weather_shown[0]
		weather_slide = 24.0
	weather_shown = types

# ---------------------------------------------------------------- screen HUD

## Draw a whole native component. Missing/corrupt pixels fall back to a
## retained compatible atlas, in the new logical rectangle (never old hitboxes).
func native_rect(view: CanvasItem, name: String, box: Rect2, fallback: String = "", source: Rect2 = Rect2()) -> void:
	var texture := client_assets.texture(name)
	if texture != null:
		if source.size == Vector2.ZERO:
			view.draw_texture_rect(texture,box,false)
		else:
			view.draw_texture_rect_region(texture,box,source)
	elif not fallback.is_empty():
		var src := Rect2(Vector2.ZERO,original_size(fallback))
		blit(view,fallback,src,box)

func native_digits(view: CanvasItem, name: String, value: int, right_top: Vector2, cell: Vector2, advance: float, slots: int, fallback: String) -> void:
	var texture := client_assets.texture(name)
	if texture == null:
		draw_number(view,fallback,value,right_top,"right",K)
		return
	var text := str(maxi(0,value))
	var factor := minf(1.0,float(slots)/text.length())
	var step := advance*K*factor
	for index in text.length():
		view.draw_texture_rect_region(texture,Rect2(right_top+Vector2((index-text.length())*step,0),cell*K*factor),Rect2(Vector2(int(text[index])*cell.x,0),cell))

func mode_scores(model) -> Array:
	if model.mode != "jewel":
		return []
	return model.jewel_state.get("scores", [0, 0]).duplicate()

## Native406b20 panel order and408180 readout. Team identity stays in the
## objective model; the local team's panel is left, independently of turn.
func jewel_panel_sample(model) -> Dictionary:
	var scores := mode_scores(model)
	if scores.is_empty():
		return {}
	var local_team := int(model.jewel_state.get("teams",[0,1])[model.seat])
	var layers: Array = []
	for team in 2:
		var value := maxi(0,int(scores[team]))
		var x := 692 if team==local_team else 749
		# Native %3d skips the first character. The narrow glyph199 supplies
		# the hundreds1 at the target100 (legal terminal score is100..124).
		var text := str(value%100).pad_zeros(2) if value>=100 else "%2d" % value
		for index in 2:
			if text[index]==" ":continue
			var anchor := Vector2(x+index*20,469)*K
			var glyph: Dictionary=jewel_art._layer("score_digits",int(text[index]),Transform2D.IDENTITY,false)
			if not glyph.is_empty():
				layers.append({"texture":glyph.texture,"source":glyph.source,"box":Rect2(anchor+glyph.target.position*K,glyph.target.size*K),"anchor":anchor,"team":team,"value":value})
		if value>=100:
			var anchor := Vector2(x-8 if team==local_team else x-7,469)*K
			var glyph: Dictionary=jewel_art._layer("score_digits",10,Transform2D.IDENTITY,false)
			if not glyph.is_empty():
				layers.append({"texture":glyph.texture,"source":glyph.source,"box":Rect2(anchor+glyph.target.position*K,glyph.target.size*K),"anchor":anchor,"team":team,"value":value})
	return {"texture":"NativeJewelPanel.png" if local_team==0 else "NativeJewelPanelB.png","rect":Layout.JEWEL_PANEL,"layers":layers}

func draw_mode_panel(view: CanvasItem, model, gold: int) -> void:
	# Header Gold is independent of the JEWEL objective scores (406990).
	native_rect(view,Layout.MODE_PANELS.solo,Rect2(Vector2(321,0)*K,Vector2(156,37)*K),"ActionBar.png")
	native_digits(view,"NativeGoldDigits.png",gold,Vector2(450,6)*K,Vector2(19,24),20,5,"gold")
	var sample := jewel_panel_sample(model)
	if sample.is_empty():return
	native_rect(view,sample.texture,sample.rect)
	for layer in sample.layers:
		view.draw_texture_rect_region(layer.texture,layer.box,layer.source)

func draw_screen(view, model, state: Dictionary) -> void:
	var plus := bool(state.get("plus", false))
	if plus:
		# Light disc: the native digits are dark.
		view.draw_circle(COMPASS_CENTER*K, 25.0*K, Color(0.93, 0.97, 1.0, 0.72), true, -1.0, true)
		draw_last_seconds(view, model)
	draw_compass(view, model)
	draw_timer(view, model)
	draw_delayboard(view, model, state)
	if plus:
		draw_turn_notice(view, model)
	native_rect(view,"NativeHeader.png",Layout.HEADER,"ActionBar.png")
	native_rect(view,"NativeFooter.png",Layout.FOOTER,"ActionBar.png")
	draw_mode_panel(view,model,int(state.gold))
	draw_weather(view, model)
	var strength := clampf(float(state.power)/100.0,0.0,1.0)
	var width := floorf(400*strength)
	if width > 0:
		native_rect(view,"NativeStrength.png",Rect2(Layout.STRENGTH.position,Vector2(width,22)*K),"StrenghtMetter.png",Rect2(0,0,width,22))
	if previous_power >= 0:
		var previous := Vector2(244+400*previous_power/100.0-10,Layout.FOOTER_Y+4)*K
		native_rect(view,"NativePreviousPower.png",Rect2(previous,Vector2(10,31)*K),"PreviousShootingStrenghtPointer.png")
	var pointer := Vector2(244+selector_x+160-6,Layout.FOOTER_Y-6)*K
	native_rect(view,"NativeSelector.png",Rect2(pointer,Vector2(11,20)*K),"ShotStrenghtSelector.png")
	var aim_name := "NativeDrag.png" if state.get("drag",false) else "NativeSlice.png"
	native_rect(view,aim_name,Rect2(Vector2(170,Layout.FOOTER_Y+2)*K,Vector2(67,39)*K))
	native_digits(view,"NativeAngleDigits.png",absi(int(state.angle)),Vector2(161,Layout.FOOTER_Y+25)*K,Vector2(8,10),8,2,"current_angle")
	if int(state.angle) < 0:
		native_rect(view,"NativeAngleMinus.png",Rect2(Vector2(138,Layout.FOOTER_Y+29)*K,Vector2(5,2)*K))
	if move_active:
		# 407860..40796f: MOVE overlays the lower charge area, not the world.
		var expanded := move_expanded and client_assets.has("NativeMoveExpanded.png")
		var sample := move_bar_sample(float(state.movement),expanded)
		native_rect(view,sample.texture,sample.frame)
		native_rect(view,"NativeMoveFill.png",sample.fill,"MovementMetter.png",Rect2(0,0,sample.fill.size.x/K,12))

## Dark plate that pulses behind the clock in the player's last seconds.
func draw_last_seconds(view: CanvasItem, model) -> void:
	if model.phase != Match.PHASE_AIM or model.active != model.seat or float(model.turn_time) > LAST_SECONDS:
		return
	var pulse := 0.5 + 0.5 * cos(float(model.turn_time) * TAU)
	var box := Rect2(Vector2(694,38)*K, Vector2(96,53)*K)
	view.draw_rect(box, Color(0.04, 0.02, 0.05, 0.75))
	view.draw_rect(box, Color(1.0, 0.78, 0.38, 0.35 + 0.65 * pulse), false, 4.0)

func draw_turn_notice(view: CanvasItem, model) -> void:
	if notice_age >= NOTICE_TIME or model.phase != Match.PHASE_AIM or model.active != model.seat:
		return
	var alpha := clampf(minf(notice_age / 0.15, (NOTICE_TIME - notice_age) / 0.4), 0.0, 1.0)
	var text := I18n.text("SUA VEZ")
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
	var box := Rect2(640.0 - width * 0.5 - 36.0, 190.0, width + 72.0, 64.0)
	view.draw_rect(box, Color(0.04, 0.11, 0.18, 0.78 * alpha))
	view.draw_rect(box, Color(1.0, 0.78, 0.38, alpha), false, 3.0)
	view.draw_string(font, Vector2(640.0 - width * 0.5, 238.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(1, 1, 1, alpha))

## Native input sets flag1/delta+1/stage0; next update clamps stage to1.
## Sampling follows presentation updates; it never changes movement rules.
func update_movement(active: bool) -> void:
	move_expanded = move_active if active else true
	move_active = active

func move_bar_sample(fraction: float, expanded: bool = true) -> Dictionary:
	# The native fill is clipped by an inclusive right bound, even at zero.
	var width := mini(400,int(400*clampf(fraction,0,1))+1)
	var origin := Vector2(169,Layout.FOOTER_Y+18)
	var pivot := Vector2.ZERO if expanded else Vector2(0,10)
	return {"texture":"NativeMoveExpanded.png" if expanded else "NativeMoveFrame.png",
		"frame":Rect2((origin+pivot)*K,Vector2(485,26 if expanded else 16)*K),
		"fill":Rect2(Vector2(244,Layout.FOOTER_Y+27)*K,Vector2(width,12)*K)}

func strength_rect() -> Rect2:
	return Layout.STRENGTH

func set_selector_from_screen(x: float) -> void:
	selector_x = clampf((x-Layout.STRENGTH.position.x)/K-160.0,-160.0,240.0)

func current_weather_art(type: String) -> Dictionary:
	var index: int = ICON_INDEX.get(type,3)
	var texture := client_assets.texture("NativeWeather.png")
	if texture != null and index < 7:
		return {"texture":texture,"source":Rect2(index*31,0,31,27),"offset":Vector2.ZERO}
	# A failed current-icon sheet must still show the current category.
	texture = textures["WeatherIcons.png"] if index < 7 else port_icons
	return {"texture":texture,"source":Rect2(index*22,0,22,22),"offset":Vector2(4,2)}

func draw_weather(view: CanvasItem, _model) -> void:
	var current := str(weather_shown[0]) if not weather_shown.is_empty() else "wind"
	var icon := current_weather_art(current)
	view.draw_texture_rect_region(icon.texture,Rect2((Vector2(81,4)+icon.offset)*K,Vector2(icon.source.size)*K),icon.source)
	for slot in range(1,mini(weather_shown.size(),5)):
		var type: String = weather_shown[slot]
		var source := Rect2(ICON_INDEX.get(type,3)*22,0,22,22)
		var target := Rect2(Vector2(175+(slot-1)*28,8)*K,Vector2(22,22)*K)
		if type in ["weakness","mirror","random"]:
			view.draw_texture_rect_region(port_icons,target,source)
		else:
			blit(view,"WeatherIcons.png",source,target)

func native_timer_available() -> bool:
	return client_assets.has("NativeTimerDigits.png") and client_assets.has("NativeTimerFraction.png") and client_assets.has("NativeTimerDot.png")

func native_wind_available() -> bool:
	return client_assets.has("NativeWindTexture.png") and client_assets.has("NativeWindDigits.png") and client_assets.has("NativeWindLabel.png")

## The native counter is20Hz; /200,/20%10,/2%10 choose the three glyphs.
## The epsilon only restores exact tick boundaries after float subtraction.
func timer_digits(model) -> Array:
	var ticks := clampi(int(floorf(float(model.turn_time)*20.0+0.000001)),0,TURN_TIME*20)
	return [ticks/200,(ticks/20)%10,(ticks/2)%10]

func wind_display(model) -> Dictionary:
	if model.weather == null:
		return {"force":0,"rotation":0.0,"digit_right":407.0}
	return {"force":maxi(0,int(model.weather.wind_force)),"rotation":-deg_to_rad(float(model.weather.wind_angle)),"digit_right":412.0 if int(model.weather.wind_force)>=10 else 407.0}

func draw_compass(view: CanvasItem, model) -> void:
	if not native_wind_available():
		draw_legacy_compass(view,model)
		return
	var state := wind_display(model)
	var center := COMPASS_CENTER*K
	# ASM4caf8a..cafd7: UV(.755,.005)+.24, quad64x64 around400,71.
	# The source already contains the red pointer: rotate the ring, not the text.
	view.draw_set_transform(center,float(state.rotation),Vector2(K,K))
	view.draw_texture_rect_region(client_assets.texture("NativeWindTexture.png"),Rect2(-32,-32,63,63),Rect2(0.755*256,0.005*256,0.24*256,0.24*256))
	view.draw_set_transform(Vector2.ZERO)
	var right: float = state.digit_right
	native_digits(view,"NativeWindDigits.png",int(state.force),Vector2(right,60)*K,Vector2(10,17),11,2,"wind")
	native_rect(view,"NativeWindLabel.png",Rect2(Vector2(391,79)*K,Vector2(19,5)*K))

func draw_legacy_compass(view: CanvasItem, model) -> void:
	var center := COMPASS_CENTER * K
	sprite(view, "CompassBackground.png", center, K)
	var squash := absf(cos(compass_spin))
	for pair in [["CompassWhiteArrow.png", 1.0], ["CompassYellowArrow.png", yellow_alpha], ["CompassRedArrow.png", red_alpha]]:
		if float(pair[1]) <= 0.0:
			continue
		view.draw_set_transform(center, compass_rotation, Vector2(K, K * squash))
		var size := original_size(pair[0])
		blit(view, pair[0], Rect2(Vector2.ZERO, size), Rect2(-size * 0.5, size), Color(1, 1, 1, float(pair[1])))
	view.draw_set_transform(center, compass_rotation, Vector2(K, K))
	var ring := original_size("CompassForeground.png")
	blit(view, "CompassForeground.png", Rect2(Vector2.ZERO, ring), Rect2(-ring * 0.5, ring), Color(1, 1, 1, 0.8))
	view.draw_set_transform(Vector2.ZERO)
	var force: int = int(model.weather.wind_force) if model.weather != null else 0
	draw_number(view, "wind", force, center - Vector2(0, 10) * K, "middle", K)

func draw_timer(view: CanvasItem, model) -> void:
	if model.phase != Match.PHASE_AIM or model.active != model.seat:
		return
	if not native_timer_available():
		draw_number(view,"timer",display_seconds(model),Vector2(780,52.5)*K,"right",K,2)
		return
	var digits := timer_digits(model)
	for index in 2:
		native_rect(view,"NativeTimerDigits.png",Rect2(Vector2(700+index*29,42)*K,Vector2(28,45)*K),"",Rect2(int(digits[index])*28,0,28,45))
	native_rect(view,"NativeTimerDot.png",Rect2(Vector2(759,81)*K,Vector2(6,6)*K))
	native_rect(view,"NativeTimerFraction.png",Rect2(Vector2(767,59)*K,Vector2(17,28)*K),"",Rect2(int(digits[2])*17,0,17,28))

## Native408180: turn number, rank2 at19, nickname at47, then delay.
## Preserve the port's16px rows, variable name width and delay layout.
func delayboard_layout(state: Dictionary) -> Dictionary:
	var names: Array = []
	var ranks: Array = []
	var widest := 0.0
	var delay_width := 0.0
	for entry in state.queue:
		var name: String = pilot_name(state, int(entry.actor))
		names.append(name)
		ranks.append(actor_rank(state, int(entry.actor)))
		widest = maxf(widest, font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, int(10*K)).x/K)
		delay_width = maxf(delay_width, number_width("delay", int(entry.delay)))
	return {"names":names,"ranks":ranks,"rank_x":19.0,"nick_x":47.0,
		"delay_width":delay_width,"delay_right":47.0+widest+delay_width+4.0}

func draw_delayboard(view, model, state: Dictionary) -> void:
	var entries: Array = state.queue
	if entries.is_empty():
		return
	var row_height := 16.0
	var base := Vector2(0, Layout.FOOTER_Y - row_height * entries.size())
	var nick_size := 10.0 * K
	var layout := delayboard_layout(state)
	for row in range(entries.size()):
		var entry: Dictionary = entries[row]
		var top := base + Vector2(0, row * row_height)
		if entry.actor == model.seat:
			var column := 1.0 if row == 0 else 4.0
			blit(view, "SelectedPlayerTurnBG.png", Rect2(column, 0, 1, 17), Rect2(top * K, Vector2(layout.delay_right + 4.0, 17) * K))
		draw_number(view, "blue_turn" if model.same_team(int(entry.actor), model.seat) else "red_turn", row, top * K, "left", K)
		view.draw_texture_rect(rank_icon(layout.ranks[row]),Rect2((top+Vector2(layout.rank_x,0))*K,Vector2(25,15)*K),false)
		var color := TEAM_BLUE if model.same_team(int(entry.actor), model.seat) else TEAM_RED
		var baseline := (top + Vector2(layout.nick_x, 12.5)) * K
		view.draw_string_outline(font, baseline, layout.names[row], HORIZONTAL_ALIGNMENT_LEFT, -1, int(nick_size), 4, Color.BLACK)
		view.draw_string(font, baseline, layout.names[row], HORIZONTAL_ALIGNMENT_LEFT, -1, int(nick_size), color)
		draw_number(view, "delay", int(entry.delay), (top + Vector2(layout.delay_right, 4.5)) * K, "right", K)

# ---------------------------------------------------------------- world HUD

func draw_world(view, model, offset: Vector2, state: Dictionary) -> void:
	for index in range(model.actors.size()):
		var actor: Dictionary = model.actors[index]
		if int(actor.hp) <= 0:
			continue
		draw_health(view, actor, Vector2(actor.pos) + offset)
		if state.get("plus", false):
			draw_health_value(view, actor, Vector2(actor.pos) + offset)
		var name: String = pilot_name(state, index)
		draw_nameplate(view, name, TEAM_BLUE if model.same_team(index, model.seat) else TEAM_RED, Vector2(actor.pos) + offset, actor_rank(state,index))
	if model.phase == Match.PHASE_AIM and model.active == model.seat and not state.paused_cpu:
		draw_crosshair(view, model, offset, state)
	if model.phase == Match.PHASE_AIM and model.active != model.seat:
		draw_balloon(view, model, offset)
	for entry in floats:
		var rise := 40.0 * (1.0 - pow(1.0 - minf(1.0, entry.age / 0.6), 2.0))
		draw_number(view, "damage", int(entry.value), Vector2(entry.x, entry.y - rise) + offset, "middle", 1.0)

## HealthBar.UpdateBarSprite: 76 px interior shared by health and shield.
static func health_segments(actor: Dictionary) -> Vector2:
	var total := float(actor.max_hp) + float(actor.get("max_shield", 0.0))
	return Vector2(floorf(76.0 * float(actor.hp) / total), ceilf(76.0 * float(actor.get("shield", 0.0)) / total))

func draw_health(view: CanvasItem, actor: Dictionary, position: Vector2) -> void:
	var center := position + Vector2(0, 40)
	sprite(view, "HealthBarFrame.png", center, 1.0)
	var inner := 76.0
	var segments := health_segments(actor)
	var health := segments.x
	var shield := segments.y
	var left := center + Vector2(-38, -1.5)
	view.draw_rect(Rect2(left, Vector2(inner, 3)), HEALTH_BLACK)
	if shield > 0.0:
		view.draw_rect(Rect2(left + Vector2(health, 0), Vector2(minf(shield, inner - health), 3)), HEALTH_BLUE)
	if health > 0.0:
		var critical := float(actor.hp) <= float(actor.max_hp) * 0.3
		view.draw_rect(Rect2(left, Vector2(health, 3)), HEALTH_RED if critical else HEALTH_GREEN)

## Energy beside the bar, then the shield in blue.
func draw_health_value(view: CanvasItem, actor: Dictionary, position: Vector2) -> void:
	var at := position + Vector2(44, 44)
	var parts := [[str(int(actor.hp)), Color("ff8a7a") if float(actor.hp) <= float(actor.max_hp) * 0.3 else Color.WHITE]]
	if int(actor.get("shield", 0)) > 0:
		parts.append(["+%d" % int(actor.shield), Color("8fb4ff")])
	for part in parts:
		view.draw_string_outline(font, at, part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color.BLACK)
		view.draw_string(font, at, part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, part[1])
		at.x += font.get_string_size(part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 3.0

## Network matches name every seat; the training names only the player.
static func pilot_name(state: Dictionary, index: int) -> String:
	var names: Array = state.get("names", [])
	if index < names.size():
		return names[index]
	return state.player_name if index == Match.PLAYER else I18n.text("Autômato")

## Rank is presentation data, separate from XP/level and combat actors.
static func actor_rank(state: Dictionary, index: int) -> int:
	var ranks: Array = state.get("actor_ranks",[])
	return Ranks.normalize(ranks[index]) if index >= 0 and index < ranks.size() else Ranks.CHICK

func rank_icon(code: int) -> AtlasTexture:
	code = Ranks.normalize(code)
	if not rank_icons.has(code):
		rank_icons[code] = Ranks.icon(code,true,false)
	return rank_icons[code]

## 462ecb..462fd7/4635be..463608: box(-41,+38), rank(1,7), text(27,9).
## Native text top47; baseline59 preserves the port's13px font/outline.
static func nameplate_layout(position: Vector2) -> Dictionary:
	return {"rank":Rect2(position+Vector2(-40,45),Vector2(25,15)),
		"baseline":position+Vector2(-14,59)}

func draw_nameplate(view: CanvasItem, name: String, color: Color, position: Vector2, rank_code: int = Ranks.CHICK) -> void:
	var size := 13
	var layout := nameplate_layout(position)
	view.draw_texture_rect(rank_icon(rank_code),layout.rank,false)
	view.draw_string_outline(font, layout.baseline, name, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 3, Color.BLACK)
	view.draw_string(font, layout.baseline, name, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func crosshair_name(model, index: int, weapon: int) -> String:
	var mob: String = str(model.VEHICLES[model.actors[index].vehicle].name)
	return "Crosshair%s%s%s.png" % [mob, ["S1", "S2", "SS"][clampi(weapon, 0, 2)], "Ally" if model.same_team(index, model.seat) else "Enemy"]

func draw_crosshair(view: CanvasItem, model, offset: Vector2, state: Dictionary) -> void:
	# Crosshair.Update: frame on the cannon, rotated with the chassis, flipped
	# with facing; pointer 29 px along the real shot direction (shot_velocity).
	var center: Vector2 = model.cannon_pivot(model.seat) + offset
	var rotation: float = model.body_rotation(model.seat)
	var facing: int = model.actors[model.seat].facing
	var flip := Vector2(-1.0 if facing == 1 else 1.0, 1.0)
	var intro := clampf(crosshair_age / CROSSHAIR_INTRO, 0.0, 1.0)
	var frame_scale := 5.0 - 4.0 * intro
	view.draw_set_transform(center, rotation, flip * frame_scale)
	var size := original_size("CrosshairFrame.png")
	blit(view, "CrosshairFrame.png", Rect2(Vector2.ZERO, size), Rect2(-size * 0.5, size), CROSSHAIR_FADE)
	if intro < 1.0:
		view.draw_set_transform(Vector2.ZERO)
		return
	view.draw_set_transform(center, rotation, flip)
	var wedge := crosshair_name(model, model.seat, int(state.weapon))
	var sectors := wedge_sectors(int(model.actors[model.seat].vehicle), int(state.weapon))
	if sectors.is_empty():
		blit(view, wedge, Rect2(Vector2.ZERO, original_size(wedge)), Rect2(-original_size(wedge) * 0.5, original_size(wedge)))
	for sector: Vector4 in sectors:
		# The sheet points left and up; the corners sit just outside its ring.
		var corners := PackedVector2Array([Vector2.ZERO, -44.0 * Vector2.from_angle(deg_to_rad(sector.x)), -44.0 * Vector2.from_angle(deg_to_rad(sector.y))])
		var turn := deg_to_rad(-sector.w)
		var uv := PackedVector2Array([Vector2(0.5, 0.5), Vector2(0.5, 0.5) + corners[1].rotated(turn) / original_size(wedge), Vector2(0.5, 0.5) + corners[2].rotated(turn) / original_size(wedge)])
		view.draw_colored_polygon(corners, Color(1, 1, 1, sector.z), uv, textures[wedge])
	var direction: Vector2 = model.shot_velocity(model.seat, float(state.aim), 100.0, int(state.weapon)).normalized()
	view.draw_set_transform(center + direction * POINTER_OFFSET, direction.angle() + PI * 0.5)
	var pointer := original_size("CrosshairPointer.png")
	blit(view, "CrosshairPointer.png", Rect2(Vector2.ZERO, pointer), Rect2(-pointer * 0.5, pointer), CROSSHAIR_FADE)
	view.draw_set_transform(Vector2.ZERO)
	var label_angle := deg_to_rad(150.0)
	var label := center + 30.0 * Vector2.from_angle(rotation + label_angle) if facing == -1 else center - 30.0 * Vector2.from_angle(rotation - label_angle)
	draw_number(view, "crosshair", int(state.angle), label - Vector2(0, 6), "middle", 1.0)

## The Bigfoot and Nak sheets paint the whole arc in one green. The others that
## have an 80% part (Mobiles.true_aim) already show it at half the opacity.
## Angles from, to, opacity and turn of each sector; empty when the sheet is enough.
static func wedge_sectors(vehicle: int, weapon: int) -> Array:
	var limits := Mobiles.aim_limits(vehicle, weapon)
	var zone := Mobiles.true_aim(vehicle, weapon)
	if vehicle == 9:
		# The JD sheets paint 10-40. Two turned copies: one gives the lower edge, the other the upper.
		var middle := (limits.x + limits.y) * 0.5
		return [Vector4(limits.x - 4, middle, 1.0, limits.x - 10), Vector4(middle, limits.y + 4, 1.0, limits.y - 40)]
	if vehicle not in [2, 3] or zone == limits:
		return []
	# The sheets run a few degrees past the legal arc.
	return [Vector4(limits.x - 4, zone.x, 0.5, 0), Vector4(zone.x, zone.y, 1.0, 0), Vector4(zone.y, limits.y + 4, 0.5, 0)]

## Crosshair.CalculateHUDAngle: angle of the real shot direction over the horizon.
static func hud_angle(model, angle: float, weapon: int, index: int = 0) -> int:
	var direction: Vector2 = model.shot_velocity(index, angle, 100.0, weapon).normalized()
	var degrees := rad_to_deg(atan2(-direction.y, absf(direction.x)))
	if degrees > 90.0:
		degrees = 90.0 - fmod(degrees, 90.0)
	return roundi(degrees)

func draw_balloon(view: CanvasItem, model, offset: Vector2) -> void:
	# TurnCounterBalloon over the other player when 20 s or less remain.
	var seconds := display_seconds(model)
	if seconds < 0 or seconds > 20:
		return
	var remaining: float = model.turn_time
	var frame := clampi(20 - seconds, 0, 20)
	var source := Rect2(Vector2((frame % 7) * 34, (frame / 7) * 31), Vector2(34, 31))
	var position: Vector2 = Vector2(model.actors[model.active].pos) + offset - Vector2(0, 120) + Vector2(0, sin(PI * 0.5 + (20.0 - remaining)) * 5.0)
	sprite(view, "TurnCounterBalloon.png", position, 1.0, source)
