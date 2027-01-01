extends RefCounted
## CPU aim in three steps (REQ-32/ADR-053), moved out of Match (ADR-081):
## begin draws the weapon and snapshots mask, actors, wind and weather; search
## scores the grid only on that snapshot (no RNG, no live state, so it may run
## on a worker thread); finish draws the aim errors. Same RNG order as before.
## While the search runs the match freezes the CPU turn clock (ADR-076).

const FlightSnapshot = preload("res://scripts/flight_snapshot.gd")
const Combat = preload("res://scripts/combat.gd")
# Aim error by difficulty (Leve, Normal, Precisa): degrees and power points.
const ANGLE_ERROR := [5.0, 2.5, 0.7]
const POWER_ERROR := [10.0, 4.0, 1.0]
# Chances of picking S2, then the SS when it is available.
const S2_CHANCE := 0.35
const SS_CHANCE := 0.45

static func begin(model) -> Dictionary:
	var index: int = model.active
	var actor: Dictionary = model.actors[index]
	var target: Dictionary = model.actors[model.foe(index)]
	var target_position := Vector2(target.pos)
	var clear_slot := false
	if model.mode=="jewel":
		clear_slot = model.JewelCombat.blocked_resistance(model.jewel_state) > 0
		var closest := INF
		for entity in model.jewel_state.entities:
			if bool(entity.removed) or bool(entity.drop) or (int(entity.type)==3 and not clear_slot):continue
			var distance := Vector2(entity.pos).distance_to(Vector2(actor.pos))
			if distance<closest:
				closest=distance
				target_position=Vector2(entity.pos)-Vector2(0,10)
	actor.facing = 1 if target_position.x > actor.pos.x else -1
	var weapon := 1 if model.rng.randf() < S2_CHANCE else 0
	if model.can_use_special(index) and model.rng.randf() < SS_CHANCE:
		weapon = 2
	var snapshot = FlightSnapshot.capture(model)
	snapshot.active = index
	model.cpu_thinking = model.is_cpu(index)
	return {"session": model.session_id, "turn": model.total_turns,
		"clear_slot": clear_slot, "best_blockage": INF,
		"actor": index, "weapon": weapon, "limits": model.aim_limits(index, weapon), "min_power": model.minimum_power(index), "snapshot": snapshot,
		"target": target_position, "jewel_baseline": model.jewel_state.scores.duplicate() if model.mode=="jewel" else [],
		"jewel_progress": model.JewelCombat.progress(model.jewel_state,index) if model.mode=="jewel" else 0.0, "best": {"angle": 45.0, "power": 65.0, "weapon": weapon}}

static func search(plan: Dictionary) -> void:
	var limits: Vector2 = plan.limits
	plan.best_score = INF
	for angle in legal_angles(limits):
		for power in [float(plan.min_power)] + Array(range(4, 101, 4)):
			score(plan, angle, float(power))
	# Refine around the best cell: range grows with force² under the C# ballistics
	# (ADR-076), so a 4-point power step alone lands about 100 px apart.
	var coarse: Dictionary = plan.best
	for angle in range(int(coarse.angle) - 4, int(coarse.angle) + 5, 2):
		for power in range(int(coarse.power) - 3, int(coarse.power) + 4):
			if angle >= limits.x and angle <= limits.y and power >= float(plan.min_power) and power <= Combat.MAX_POWER:
				score(plan, angle, power)

## Predicts one grid cell on the plan snapshot and keeps it if it lands closer
## or, with `by_damage`, if it hurts more.
static func score(plan: Dictionary, angle: int, power: float) -> void:
	var index: int = plan.actor
	var impact: Dictionary = plan.snapshot.predict_shot(index, angle, power, plan.weapon)
	var distance := Vector2(impact.position).distance_to(plan.target)
	if plan.snapshot.mode=="jewel":
		# Only break a penalty-only deadlock. Prefer reopening the draw,
		# then partial progress. Normal scoring still breaks ties.
		if plan.clear_slot:
			if impact.jewel_blockage > plan.best_blockage: return
			if impact.jewel_blockage < plan.best_blockage:
				plan.best_blockage = impact.jewel_blockage
				plan.best_score = INF
		var team := int(plan.snapshot.teams[index])
		var score_delta := int(impact.jewel_scores[team])-int(plan.jewel_baseline[team])
		var enemy_delta := int(impact.jewel_scores[1-team])-int(plan.jewel_baseline[1-team])
		distance=distance*0.01-1000.0*(score_delta-enemy_delta)-10.0*(float(impact.jewel_damage)-float(plan.jewel_progress))
	elif bool(plan.get("by_damage", false)) and float(impact.damage) > 0.0:
		# CpuTactics, ADR-189: below every distance; the distance breaks ties.
		distance = distance * 0.001 - float(impact.damage)
	elif int(impact.actor) >= 0 and not plan.snapshot.same_team(index, int(impact.actor)):
		distance -= 20.0
	elif plan.snapshot.mode!="jewel" and plan.snapshot.same_team(index, int(impact.actor)):
		distance += 500.0
	if distance < float(plan.best_score):
		plan.best_score = distance
		plan.best = {"angle": float(angle), "power": float(power), "weapon": plan.weapon, "score": distance, "hit": int(impact.actor) >= 0 and not plan.snapshot.same_team(index, int(impact.actor))}

static func finish(model, plan: Dictionary) -> Dictionary:
	if plan.session != model.session_id or plan.turn != model.total_turns or plan.actor != model.active or plan.snapshot == null:
		return {}
	var best: Dictionary = plan.best
	var limits: Vector2 = plan.limits
	# The scene widens the first shots of the accurate CPU (CpuTactics.aim_scale).
	var scale := float(plan.get("error_scale", 1.0))
	var angle_error: float = ANGLE_ERROR[model.difficulty] * scale
	var power_error: float = POWER_ERROR[model.difficulty] * scale
	best.angle = clampf(float(best.angle) + model.rng.randf_range(-angle_error, angle_error), limits.x, limits.y)
	best.power = clampf(float(best.power) + model.rng.randf_range(-power_error, power_error), float(plan.min_power), Combat.MAX_POWER)
	plan.snapshot = null
	model.cpu_thinking = false
	return best

static func legal_angles(limits: Vector2) -> Array:
	var result: Array = []
	for angle in range(int(limits.x), int(limits.y) + 1, 5):
		result.append(angle)
	if result.is_empty() or int(result[-1]) != int(limits.y):
		result.append(int(limits.y))
	return result
