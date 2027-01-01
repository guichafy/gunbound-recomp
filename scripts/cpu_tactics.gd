extends RefCounted
## CPU movement and items (REQ-08 refinement, ADR-168). Declared offline
## adaptation: the Thor's Hammer client has no CPU, so nothing here claims
## parity. The CPU uses the same TurnActions, budgets and item rules as the
## player; this module only decides what to ask for.
##
## Order inside a CPU turn (never draws from the match RNG, so the aim draw
## order of CpuPlanner stays the same; only the state it sees changes):
## 1. heal_slot: an Energy Up when the CPU is low (instant, before aiming).
## 2. begin_move/search_move/finish_move: compare a few reachable spots on a
##    snapshot and walk to one whose shot scores clearly better.
## 3. CpuPlanner aims from the final spot, as before.
## 4. attack_slot: a shot item when the chosen aim is predicted to hit the
##    opponent mobile.

const FlightSnapshot = preload("res://scripts/flight_snapshot.gd")
const CpuPlanner = preload("res://scripts/cpu_planner.gd")
const Items = preload("res://scripts/items.gd")
const Combat = preload("res://scripts/combat.gd")

# A walk must improve the planner score by this much (px). Every spot is
# scored each turn, so the CPU repositions whenever a nearby spot is better
# (0.27.1: the 0.27.0 rule only walked from poor spots and rarely moved).
const MOVE_GAIN := 3.0
# Score penalty for spending the whole movement budget.
const MOVE_COST := 2.0
# Fractions of the remaining budget tried on each side.
const MOVE_FRACTIONS := [0.5, 1.0]
# Easy CPU (ADR-179): half the walk, only when it clearly helps, and no items.
const EASY := 0
const EASY_MOVE_FRACTIONS := [0.5]
const EASY_MOVE_GAIN := 30.0
# The accurate CPU reads the wind over its first shots: error multiplier per
# own turn, then 1. Turns count from 1.
const ACCURATE := 2
const ACCURATE_SCALE := [5.0, 3.0, 1.75]
# Do not end a walk this close to a fall into the void.
const EDGE_MARGIN := 18.0
# Coarse grid of the movement search (cheaper than the aim grid).
const MOVE_ANGLE_STEP := 10
const MOVE_POWER_STEP := 8
# Fixed step used to simulate and replay a walk.
const WALK_STEP := 1.0 / 60.0
# Heal only at or below this share of max energy, and never past the cap.
const HEAL_BELOW := 0.7
# Planner score that also counts as a hit when the plan has no "hit" flag.
const HIT_SCORE := 0.0
# Shot items in order of preference when a hit is predicted.
const ATTACK_ITEMS := ["dual", "dual_plus", "power_up", "thunder", "blood"]
# Blood costs energy: only while healthy.
const BLOOD_ABOVE := 0.6

## Slot of the Energy Up to use now, or -1.
static func heal_slot(model) -> int:
	var index: int = model.active
	if not model.is_cpu(index) or model.difficulty == EASY:
		return -1
	var actor: Dictionary = model.actors[index]
	var max_hp := float(actor.max_hp)
	if max_hp <= 0.0 or float(actor.hp) > max_hp * HEAL_BELOW:
		return -1
	var missing := max_hp - float(actor.hp)
	var best := -1
	var best_heal := 0.0
	for slot in actor.get("items", []).size():
		var id: String = actor.items[slot].id
		var rules: Dictionary = Items.definition(id)
		if str(rules.get("effect", "")) != "heal" or not model.can_use_item(index, slot):
			continue
		var heal := max_hp * float(rules.heal_percent) / 100.0
		# Prefer the largest heal that is not wasted; else the largest one.
		var fits := heal <= missing
		var best_fits := best >= 0 and best_heal <= missing
		if best < 0 or (fits and not best_fits) or (fits == best_fits and (heal > best_heal if fits else heal < best_heal)):
			best = slot
			best_heal = heal
	return best

## Slot of a shot item for `plan` (from CpuPlanner.finish), or -1.
## Turn items lock SS, so an SS plan never takes one.
static func attack_slot(model, plan: Dictionary) -> int:
	var index: int = model.active
	if plan.is_empty() or not model.is_cpu(index) or model.difficulty == EASY:
		return -1
	if not bool(plan.get("hit", float(plan.get("score", INF)) <= HIT_SCORE)):
		return -1
	if model.Mobiles.is_special(model.actors[index].vehicle, int(plan.weapon)):
		return -1
	var actor: Dictionary = model.actors[index]
	for id in ATTACK_ITEMS:
		if id == "blood" and float(actor.hp) <= float(actor.max_hp) * BLOOD_ABOVE:
			continue
		for slot in actor.get("items", []).size():
			if actor.items[slot].id == id and model.can_use_item(index, slot):
				return slot
	return -1

## Aim error multiplier for the CPU's current turn.
static func aim_scale(model) -> float:
	var turn := int(model.actors[model.active].turns) - 1
	if model.difficulty != ACCURATE or turn < 0 or turn >= ACCURATE_SCALE.size():
		return 1.0
	return ACCURATE_SCALE[turn]

## CpuPlanner.begin plus the scale of this turn. Same RNG draws. Above the easy
## level the CPU looks for the most damage, so it also seeks the bright aim arc.
static func begin_aim(model) -> Dictionary:
	var plan: Dictionary = model.begin_cpu_plan()
	plan.error_scale = aim_scale(model)
	plan.by_damage = model.difficulty != EASY
	return plan

## Snapshot of the spots the CPU can reach this turn. No RNG.
static func begin_move(model) -> Dictionary:
	var index: int = model.active
	if not model.is_cpu(index) or not model.can_act(index) or model.movement_left <= 0.0 or model.mode == "jewel":
		return {}
	var target: Vector2 = model.actors[model.foe(index)].pos
	var here = FlightSnapshot.capture(model)
	here.active = index
	var candidates: Array = [{"x": float(model.actors[index].pos.x), "moved": 0.0, "snapshot": here}]
	for direction in [-1.0, 1.0]:
		var sim = _walk_copy(model)
		var budget: float = model.movement_left
		var stops: Array = []
		for fraction in (EASY_MOVE_FRACTIONS if model.difficulty == EASY else MOVE_FRACTIONS):
			stops.append(budget * float(fraction))
		var start_x := float(sim.actors[index].pos.x)
		for stop in stops:
			_walk_sim(sim, index, direction, stop - absf(float(sim.actors[index].pos.x) - start_x))
			var moved := absf(float(sim.actors[index].pos.x) - start_x)
			if int(sim.actors[index].hp) <= 0 or moved < 4.0 or _near_edge(sim, index):
				break
			if candidates.any(func(c): return is_equal_approx(float(c.x), float(sim.actors[index].pos.x))):
				break
			var spot = FlightSnapshot.capture(sim)
			spot.active = index
			candidates.append({"x": float(sim.actors[index].pos.x), "moved": moved, "snapshot": spot, "direction": direction})
	model.cpu_thinking = true
	return {"session": model.session_id, "turn": model.total_turns, "actor": index, "target": target,
		"budget": float(model.movement_left), "limits": model.aim_limits(index, 0), "min_power": model.minimum_power(index),
		"gain": EASY_MOVE_GAIN if model.difficulty == EASY else MOVE_GAIN,
		"by_damage": model.difficulty == ACCURATE,
		"candidates": candidates, "best": 0, "scores": []}

## Scores each spot with the S1 coarse grid on its own snapshot. Worker-safe.
static func search_move(plan: Dictionary) -> void:
	if plan.is_empty():
		return
	var scores: Array = []
	for candidate in plan.candidates:
		var probe := {"actor": plan.actor, "weapon": 0, "snapshot": candidate.snapshot, "target": plan.target,
			"by_damage": plan.by_damage, "best_score": INF, "best": {}}
		for angle in _angles(plan.limits):
			for power in range(maxi(4, int(ceil(float(plan.min_power)))), 101, MOVE_POWER_STEP):
				CpuPlanner.score(probe, angle, float(power))
		scores.append(float(probe.best_score) + MOVE_COST * float(candidate.moved) / maxf(1.0, float(plan.budget)))
	plan.scores = scores
	plan.best = choose(scores, float(plan.gain))

## Index of the spot to walk to; 0 (stay) unless a walk gains `gain`.
## Ties keep the spot found first (nearest on the left, then the right).
static func choose(scores: Array, gain: float = MOVE_GAIN) -> int:
	var best := 0
	for i in scores.size():
		if float(scores[i]) < float(scores[best]):
			best = i
	if best != 0 and float(scores[0]) - float(scores[best]) < gain:
		best = 0
	return best

## Target x to walk to, or NAN to stay. Drops stale plans.
static func finish_move(model, plan: Dictionary) -> float:
	model.cpu_thinking = false
	if plan.is_empty() or plan.session != model.session_id or plan.turn != model.total_turns or plan.actor != model.active:
		return NAN
	var chosen: Dictionary = plan.candidates[int(plan.best)]
	for candidate in plan.candidates:
		candidate.snapshot = null
	return NAN if int(plan.best) == 0 else float(chosen.x)

## Direction (-1, 0, 1) of the next walk step toward `target_x`.
static func walk_direction(model, target_x: float) -> float:
	if is_nan(target_x) or not model.can_act(model.active) or model.movement_left <= 0.0:
		return 0.0
	var dx := target_x - float(model.actors[model.active].pos.x)
	return 0.0 if absf(dx) < 1.0 else signf(dx)

## Synchronous walk for headless matches and tests, through `actions`.
static func walk(model, actions, target_x: float) -> void:
	for i in 600:
		var direction := walk_direction(model, target_x)
		if direction == 0.0:
			return
		var before := float(model.actors[model.active].pos.x)
		var step := minf(WALK_STEP, absf(target_x - before) / 60.0)
		if not actions.move(direction, maxf(step, 0.0001)) or is_equal_approx(before, float(model.actors[model.active].pos.x)):
			return

## Full CPU turn without the scene: item, walk, aim, shot item, fire.
## Returns the fired plan, or {} if no shot was fired.
static func play_turn(model, actions) -> Dictionary:
	var heal := heal_slot(model)
	if heal >= 0:
		actions.use_item(heal)
	var move := begin_move(model)
	search_move(move)
	walk(model, actions, finish_move(model, move))
	var plan: Dictionary = begin_aim(model)
	model.search_cpu_plan(plan)
	plan = model.finish_cpu_plan(plan)
	var item := attack_slot(model, plan)
	if item >= 0:
		actions.use_item(item)
	if plan.is_empty() or not actions.fire(plan.angle, plan.power, plan.weapon):
		return {}
	plan["item"] = item
	return plan

static func _walk_copy(model):
	var sim = FlightSnapshot.capture(model)
	sim.active = model.active
	sim.phase = model.PHASE_AIM
	sim.movement_left = model.movement_left
	return sim

static func _walk_sim(sim, index: int, direction: float, distance: float) -> void:
	var guard := 0
	while distance > 0.01 and sim.movement_left > 0.0 and int(sim.actors[index].hp) > 0 and guard < 600:
		guard += 1
		var before := float(sim.actors[index].pos.x)
		sim.move_actor(direction, minf(WALK_STEP, distance / 60.0))
		var moved := absf(float(sim.actors[index].pos.x) - before)
		if moved <= 0.0:
			return
		distance -= moved

static func _near_edge(sim, index: int) -> bool:
	var pos: Vector2 = sim.actors[index].pos
	for side in [-EDGE_MARGIN, EDGE_MARGIN]:
		if sim.terrain.is_void(sim.terrain.surface_at(pos.x + side, pos.y + 8.0)):
			return true
	return false

static func _angles(limits: Vector2) -> Array:
	var result: Array = []
	for angle in range(int(limits.x), int(limits.y) + 1, MOVE_ANGLE_STEP):
		result.append(angle)
	if result.is_empty() or int(result[-1]) != int(limits.y):
		result.append(int(limits.y))
	return result
