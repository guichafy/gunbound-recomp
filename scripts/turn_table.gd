extends RefCounted
## Turn order and team standing for 2 to 8 seats. The match keeps phase, actors
## and events. The 1×1 training is the two-seat case, with its original results.

const Mobiles = preload("res://scripts/mobiles.gd")
const DelayUnits = preload("res://scripts/delay_units.gd")
# Delay units are the original ones ÷ 7.5 (delay_units.gd, MAGE_0_4.md).
const DELAY_SCALE := DelayUnits.SCALE
# The client's initiative cells store ten ticks per cost unit (0x45d581).
const TICKS_PER_DELAY := 10.0 * DELAY_SCALE
# NetworkObjectParameters.TurnSkipDelayCost (ADR-076): passing pays no time term.
const PASS_COST := 200.0 / DELAY_SCALE
# Whole seconds charged for a CPU shot instead of its real search time (ADR-076).
const CPU_THINK_SECONDS := 2

static func other(index: int) -> int:
	return 1 - index

## The one ordering rule: lowest readiness first; equal readiness puts
## `first_on_tie` ahead. Entries carry the delay still to wait from `clock`.
## Further ties follow the seats after it. `seats` limits who takes part.
static func order(ready: Array, clock: float, first_on_tie: int, seats: Array = []) -> Array:
	var indexes: Array = seats.duplicate() if not seats.is_empty() else range(ready.size())
	var count := ready.size()
	indexes.sort_custom(func(a: int, b: int) -> bool:
		var gap := float(ready[a]) - float(ready[b])
		if not is_zero_approx(gap):
			return gap < 0.0
		return posmod(a - first_on_tie, count) < posmod(b - first_on_tie, count))
	return indexes.map(func(index: int) -> Dictionary:
		return {"actor": index, "ready": float(ready[index]), "delay": maxf(0.0, float(ready[index]) - clock)})

static func readiness(model) -> Array:
	return model.actors.map(func(actor): return float(actor.ready))

## Seats still in the turn order. A duel ends with its first knockout, so it
## keeps both; larger matches go on without the fallen pilots.
static func seats(model) -> Array:
	var all: Array = range(model.actors.size())
	if all.size() == 2:
		return all
	var standing: Array = all.filter(func(index): return int(model.actors[index].hp) > 0)
	return standing if not standing.is_empty() else all

static func after(model, index: int) -> int:
	return (index + 1) % model.actors.size()

## Teams with at least one mobile standing, in team order.
static func standing_teams(model) -> Array:
	var result: Array = []
	for team in 2:
		for index in model.actors.size():
			if int(model.teams[index]) == team and int(model.actors[index].hp) > 0:
				result.append(team)
				break
	return result

static func decided(model) -> bool:
	return standing_teams(model).size() < 2

# 0x4257b0 includes ties. Simultaneous returns use the same pre-return queue.
static func _next_order(model, ready: Array, first: int) -> Array:
	var participants := seats(model)
	var queue := order(ready, model.clock, first, participants)
	if model.jewel_state.is_empty() or queue.size() < 2:
		return queue
	var changed := false
	for index in participants:
		var actor: Dictionary = model.actors[index]
		if actor.jewel_waiting and actor.jewel_respawn_turn >= 0 and actor.jewel_respawn_turn <= model.total_turns + 1:
			ready[index] = queue[1].ready + actor.jewel_return_ticks / TICKS_PER_DELAY
			changed = true
	return order(ready, model.clock, first, participants) if changed else queue

static func schedule(model, index: int, delay: float) -> void:
	# The turn is over: item effects are dismissed (also after a pass, ADR-058).
	model.actors[index].turn_item = ""
	var ready := readiness(model)
	ready[index] = maxf(ready[index], model.clock) + delay
	# Equal readiness favours the next seat: no strict alternation (REQ-06).
	model.active = _next_order(model, ready, after(model, index))[0].actor
	for seat in ready.size():
		model.actors[seat].ready = ready[seat]
	model.clock = float(model.actors[model.active].ready)
	model.begin_turn()

static func pass_turn(model) -> void:
	if model.phase != model.PHASE_AIM:
		return
	model.events.append({"type": "pass", "actor": model.active})
	var delay := PASS_COST + float(model.VEHICLES[model.actors[model.active].vehicle].delay)
	schedule(model, model.active, delay)

## Whole seconds of the turn spent so far (ComputeTurnDelay: (400 − clock) / 20 ticks).
## The CPU does not read the wall clock: its search time depends on the machine
## (worker thread, export target), so it pays a fixed think time (ADR-076).
static func elapsed_seconds(model) -> int:
	if model.is_cpu(model.active):
		return CPU_THINK_SECONDS
	return maxi(0, floori(float(model.TURN_TIME) - float(model.turn_time) + 0.000001))

## Original delay of a shot (ADR-076): table cost (base + shot, C# attribute
## discount) + seconds spent before firing × characterdata [29]. Both the
## scheduler and the initiative preview read this, so they cannot disagree.
static func shot_cost(model, index: int, weapon: int, elapsed: int) -> float:
	var vehicle: Dictionary = model.VEHICLES[model.actors[index].vehicle]
	var time_term := float(elapsed * int(vehicle.get("time_delay", 0))) / DELAY_SCALE
	return float(model.weapon_rules(index, weapon).delay) + float(vehicle.delay) + time_term

static func shot_ticks(model, index: int, weapon: int, elapsed: int) -> int:
	return roundi(shot_cost(model, index, weapon, elapsed) * TICKS_PER_DELAY)

static func return_ticks(model, index: int) -> int:
	var actor: Dictionary = model.actors[index]
	if roundi(actor.ready * TICKS_PER_DELAY) < 10:
		return 10
	# Use the pilot's own shot, or T1 at zero seconds before the first shot.
	var ticks: int = actor.jewel_shot_ticks
	if ticks == 0:
		ticks = shot_ticks(model, index, 0, 0)
	return ticks >> 1

static func initiative_preview(model, weapon: int) -> Array:
	var ready := readiness(model)
	if model.phase in [model.PHASE_AIM, model.PHASE_FLIGHT, model.PHASE_SETTLE]:
		var count := Mobiles.weapon_count(model.actors[model.active].vehicle)
		var selected: int = clampi(weapon, 0, count - 1) if model.phase == model.PHASE_AIM else int(model.shot_weapon)
		# SortTurnOrderByDelay previews with the live clock; after firing the spent time is fixed.
		var elapsed: int = elapsed_seconds(model) if model.phase == model.PHASE_AIM else int(model.shot_elapsed)
		ready[model.active] = maxf(ready[model.active], model.clock) + shot_cost(model, model.active, selected, elapsed)
	return _next_order(model, ready, after(model, model.active))

## Order by current readiness only (no pending shot), same tie rule as schedule().
static func current_order(model) -> Array:
	return order(readiness(model), model.clock, after(model, model.active), seats(model))

static func check_end(model) -> bool:
	var standing := standing_teams(model)
	if standing.size() > 1:
		return false
	# `winner` is a team; in a duel each seat is its own team.
	model.winner = -1 if standing.is_empty() else int(standing[0])
	model.phase = model.PHASE_FINISHED
	model.projectiles.clear()
	model.events.append({"type": "finished", "winner": model.winner})
	return true
