extends RefCounted
## Presentation-only animation. Draw calls receive a context, not the game node.

const Match = preload("res://scripts/match.gd")
const Mobiles = preload("res://scripts/mobiles.gd")
const SpritePose = preload("res://scripts/sprite_pose.gd")
const IceEffects = preload("res://scripts/ice_effects.gd")

const MobileLooks = preload("res://scripts/mobile_looks.gd")
const USING_ITEM_TIME := MobileLooks.USING_ITEM_TIME
const SS_SHADE_MAX := 192
const SS_SHADE_TICKS := 20
var ss_shade_alpha := 0
var _ss_clear_tick := -1
var motion: Array = []
var sprites: Dictionary = {}

func bind_sprites(active_sprites: Dictionary) -> void:
	sprites = active_sprites

func source_duration(index: int, pose: String, fallback: float, weapon: int = 0) -> float:
	var state: Dictionary = motion[index]
	var sprite = sprites.get(int(state.vehicle))
	if bool(state.get("native_animation",false)) and sprite != null:
		var duration: float = sprite.pose_duration(pose,weapon,false)
		if duration > 0.0:
			return duration
	return fallback


func reset(actors: Array) -> void:
	ss_shade_alpha = 0
	_ss_clear_tick = -1
	motion.clear()
	for actor in actors:
		var spec: Dictionary = Mobiles.definition(actor.vehicle)
		var sprite = sprites.get(int(actor.vehicle))
		var native: bool = sprite != null and sprite.native_animation
		motion.append({"vehicle":int(actor.vehicle), "native_animation":native, "pos": Vector2(actor.pos), "previous": Vector2(actor.pos), "moving": 0.0, "recoil": 0.0, "hurt": 0.0, "hurt_pose": "hurt", "hurt_flip": false, "shock": 0.0, "falling": 0.0, "unable": 0.0, "using": 0.0, "dead": 0.0, "rotation": 0.0, "pose": "idle", "pose_age": 0.0, "wheel_phase": 0.0, "hurt_time": float(spec.hurt), "death_time": float(spec.death)})
		var index := motion.size()-1
		motion[index].death_time = source_duration(index,"destroyed",float(spec.death))

## Starts `pose` now and arms its timer (`timer` field of the motion state).
func start_pose(index: int, pose: String, timer: String, duration: float) -> void:
	motion[index][timer] = duration
	motion[index].pose = pose
	motion[index].pose_age = 0.0

func react(event: Dictionary) -> void:
	# A Dual second volley replays the shooting animation (OnStartInteracting).
	if event.type in ["fire", "volley"]:
		motion[event.actor]["recoil_weapon"] = int(event.get("weapon", 0))
		start_pose(event.actor, "recoil", "recoil", Mobiles.ShotTiming.pose_duration(int(event.get("vehicle", Mobiles.DEFAULT_ID)), int(event.get("weapon", 0))))
	elif event.type == "item":
		# Mobile.UseItem: ActorFlipbookState.UsingItem, 20 frames at 19 fps.
		start_pose(event.actor, "using_item", "using", source_duration(event.actor,"using_item",USING_ITEM_TIME))
	elif event.type == "teleport":
		# ForceChangePosition: the mobile appears at the beacon, no slide.
		motion[event.actor].pos = Vector2(event.to)
		motion[event.actor].previous = Vector2(event.to)
	elif event.type == "ice_effect":
		# 45db20 blocks the T2 reaction during firing. The SS area pose is
		# issued separately by 4759b0 and can interrupt that action.
		if int(event.get("weapon", -1)) == 1 and motion[event.actor].pose == "recoil":
			return
		var ticks := 0
		for duration in IceEffects.pose(int(motion[event.actor].vehicle)).durations:
			ticks += int(duration)
		# A hurt timer shares the native action slot; this never expires state.
		motion[event.actor].hurt_pose = "ice"
		start_pose(event.actor,"ice","hurt",ticks * 0.05)
	elif event.type in ["damage", "shield_damage", "pilot_hit"]:
		var kind := str(event.get("kind", ""))
		if kind == "ice_silent" or (kind == "ice_blast" and motion[event.actor].pose == "recoil"):
			return
		if kind == "shock":
			start_pose(event.actor, "shock", "shock", source_duration(event.actor,"shock",1.0))
		else:
			# Two hurt animations alternate (MobileFlipbook second damage).
			var alternate: bool = bool(motion[event.actor].hurt_flip)
			motion[event.actor].hurt_flip = not alternate
			motion[event.actor].hurt_pose = "hurt_2" if alternate else "hurt"
			start_pose(event.actor, str(motion[event.actor].hurt_pose), "hurt", source_duration(event.actor,str(motion[event.actor].hurt_pose),float(motion[event.actor].hurt_time)))
	elif event.type == "fall":
		start_pose(event.actor, "falling", "falling", source_duration(event.actor,"falling",1.0))
	elif event.type == "blocked":
		start_pose(event.actor, "unable", "unable", source_duration(event.actor,"unable",1.0))

func _update_ss_shade(model) -> void:
	# 0x4b7b26 starts the ramp with sfire, before the first projectile.
	# The offline flight phase includes delayed shells and their children.
	if model.shot_weapon != Match.SPECIAL_WEAPON:
		ss_shade_alpha = 0
		_ss_clear_tick = -1
	elif model.phase == Match.PHASE_FLIGHT:
		_ss_clear_tick = -1
		var ticks := roundi(model.flight_elapsed / Mobiles.ShotTiming.STEP)
		@warning_ignore("integer_division")
		ss_shade_alpha = SS_SHADE_MAX * mini(ticks, SS_SHADE_TICKS) / SS_SHADE_TICKS
	else:
		# 0x4c1a9f: removal counts as tick 1 of state 5. At 20 the
		# client clears the state directly, even across a turn change.
		if _ss_clear_tick < 0:
			_ss_clear_tick = model.spark_tick + SS_SHADE_TICKS - 1
		ss_shade_alpha = SS_SHADE_MAX if model.spark_tick < _ss_clear_tick else 0

func tick(model, delta: float, charging: bool = false, selected_weapon: int = 0, cpu_charging: bool = false, cpu_weapon: int = 0) -> void:
	_update_ss_shade(model)
	for index in range(motion.size()):
		var state: Dictionary = motion[index]
		var actor: Dictionary = model.actors[index]
		state.moving = 0.16 if absf(actor.pos.x - state.previous.x) > 0.01 else maxf(0.0, state.moving - delta)
		state.wheel_phase += (actor.pos.x - state.previous.x) / 15.0
		state.previous = actor.pos
		state.pos = Vector2(state.pos).lerp(actor.pos, 1.0 - exp(-delta * 18.0))
		state.rotation = lerp_angle(float(state.rotation), model.body_rotation(index), 1.0 - exp(-delta * 18.0))
		state.recoil = maxf(0.0, state.recoil - delta)
		state.hurt = maxf(0.0, state.hurt - delta)
		if state.hurt_pose == "ice" and state.hurt < 0.000000001:
			state.hurt = 0.0
		state.shock = maxf(0.0, state.shock - delta)
		state.falling = maxf(0.0, state.falling - delta)
		state.unable = maxf(0.0, state.unable - delta)
		state.using = maxf(0.0, state.using - delta)
		if actor.hp <= 0:
			state.dead += delta
		var pose := state_name(model, index, charging, cpu_charging)
		if pose == "charging":
			pose += "_" + str(selected_weapon if index == model.seat else cpu_weapon)
		if state.pose != pose:
			state.pose = pose
			state.pose_age = 0.0
		else:
			state.pose_age += delta

func state_name(model, index: int, charging: bool, cpu_charging: bool = false) -> String:
	if model.actors[index].hp <= 0:
		return "destroyed"
	if motion[index].shock > 0.0:
		return "shock"
	if motion[index].hurt > 0.0:
		return str(motion[index].hurt_pose)
	if motion[index].falling > 0.0:
		return "falling"
	if motion[index].unable > 0.0:
		return "unable"
	if motion[index].recoil > 0.0:
		return "recoil"
	if motion[index].using > 0.0:
		return "using_item"
	if (charging and index == model.seat) or (cpu_charging and index == model.active and index != model.seat):
		return "charging"
	if motion[index].moving > 0.0:
		return "moving"
	return "idle"

func selected_weapon(model, index: int, ctx: Dictionary) -> int:
	return weapon_for_pose(model, index, ctx, state_name(model, index, bool(ctx.charging), bool(ctx.cpu_charging)))

## Weapon an actor shows: its selection, or during the recoil the shot it fired
## (last_shots), so a short turn cannot swap the SS recoil for S1.
func weapon_for_pose(model, index: int, ctx: Dictionary, pose: String) -> int:
	if pose == "recoil":
		return int(motion[index].get("recoil_weapon", model.last_shots[index].get("weapon", 0)))
	return int(ctx.player_weapon) if index == model.seat else int(ctx.cpu_weapon)

func atlas_frame(model, index: int, ctx: Dictionary) -> int:
	var actor: Dictionary = model.actors[index]
	var state: Dictionary = motion[index]
	var weapon := selected_weapon(model, index, ctx)
	var pose := state_name(model,index,bool(ctx.charging),bool(ctx.cpu_charging))
	var age: float = state.dead if pose == "destroyed" and bool(state.get("native_animation",false)) else state.pose_age
	return ctx.atlas.frame_index(pose,age,weapon,Mobiles.low_health(actor))

func presentation(index: int, rig, clock: float, weapon: int) -> Dictionary:
	# A separate history per actor; interrupted transitions start at the last
	# displayed geometry, not at an unrelated frame of the previous pose.
	var state: Dictionary = motion[index]
	var target: Dictionary = rig.sample(state.pose,float(state.pose_age),weapon,clock)
	var visual: Dictionary = state.get("visual",{})
	if visual.is_empty():
		visual = {"pose":state.pose,"age":state.pose_age,"weapon":weapon,"started":clock-0.14,"from":target.duplicate(true),"current":target}
		state.visual = visual
	elif visual.pose != state.pose or visual.weapon != weapon or float(state.pose_age) < float(visual.age):
		visual.from = visual.current.duplicate(true)
		visual.started = clock
		visual.pose = state.pose
		visual.weapon = weapon
	visual.age = state.pose_age
	var weight := smoothstep(0.0,0.14,maxf(0.0,clock-float(visual.started)))
	if weight >= 1.0:
		visual.current = target
		return target
	var result := target.duplicate(true)
	for field in ["body_offset","pilot_anchor"]:
		result[field] = Vector2(visual.from[field]).lerp(target[field],weight)
	for field in ["body_angle","barrel_angle","pilot_angle"]:
		result[field] = lerp_angle(float(visual.from[field]),float(target[field]),weight)
	visual.current = result
	return result

## Native atlas poses supply their own destruction/damage frames. The old
## rolling/fading treatment remains confined to the other presentation paths.
func visual_style(index: int, actor: Dictionary, time: float) -> Dictionary:
	var state: Dictionary = motion[index]
	var dead: float = state.dead
	var duration: float = state.death_time
	var native := bool(state.get("native_animation",false))
	var rotation: float = state.rotation
	if actor.hp <= 0 and not native:
		rotation += dead*float(actor.facing)*0.8
	var alpha := clampf(1.0-dead/duration,0.0,1.0) if actor.hp <= 0 and not native else 1.0
	var color := Color(1,0.65,0.6,alpha) if state.hurt > 0.0 and not native and int(time*24.0)%2 == 0 else Color(1,1,1,alpha)
	return {"visible":actor.hp > 0 or dead < duration,"rotation":rotation,"color":color}

func draw_actor(view: Node2D, model, index: int, offset: Vector2, ctx: Dictionary) -> void:
	var actor: Dictionary = model.actors[index]
	var state: Dictionary = motion[index]
	var pos: Vector2 = state.pos
	var time: float = float(ctx.elapsed)
	var style := visual_style(index,actor,time)
	if not style.visible:
		return
	var rotation: float = style.rotation
	var color: Color = style.color
	view.draw_set_transform(pos + offset)
	view.draw_style_box(ctx.shadow, Rect2(-40, 21, 80, 9))
	view.draw_set_transform(Vector2.ZERO)
	var atlas = ctx.atlas
	var weapon := weapon_for_pose(model, index, ctx, state.pose)
	var avatar_context: Dictionary = ctx.get("avatar_context",{}).duplicate()
	avatar_context.rig_state = presentation(index,atlas.hd_rig,time,weapon)
	atlas.draw(view, SpritePose.new(pos + offset, 60.0, actor.facing, {"rotation": rotation, "frame": atlas_frame(model, index, ctx),
		"color": color, "pose": state.pose, "age": state.pose_age, "weapon": weapon, "low_health": Mobiles.low_health(actor),
		"wheel_phase": state.wheel_phase, "avatar_context": avatar_context}))
	if bool(Mobiles.definition(int(actor.vehicle)).smoke) and int(actor.hp) > 0 and Mobiles.low_health(actor):
		var puff := fposmod(time, 0.8) / 0.8
		view.draw_circle(pos + offset + Vector2(8.0 * float(actor.facing), -20.0 - puff * 18.0), 2.5 + puff * 3.5, Color(0.78, 0.78, 0.8, (1.0 - puff) * 0.4))
