extends "res://tests/support/suite.gd"
## ADR-168: CPU movement and items in the offline 1×1 training (adaptation).
## The CPU goes through TurnActions with the same budgets and item rules as
## the player, never touches the match RNG while deciding, and only walks
## when a reachable spot clearly improves its shot.

const Match = preload("res://scripts/match.gd")
const Actions = preload("res://scripts/turn_actions.gd")
const Tactics = preload("res://scripts/cpu_tactics.gd")
const Items = preload("res://scripts/items.gd")
const Maps = preload("res://scripts/maps.gd")
const CpuPlanner = preload("res://scripts/cpu_planner.gd")

## Procedural arena, CPU opening, calm weather.
func cpu_first(loadout: Array, seed_value: int = 7):
	var model = Match.new()
	model.start(2, 1, seed_value, "", "original", null, [])
	model.actors[Match.CPU].items = []
	for id in loadout:
		model.actors[Match.CPU].items.append({"id": id, "used": false})
	model.weather.wind_force = 0
	model.weather.columns.clear()
	model.weather.queue[0].type = "wind"
	model.wind = Vector2.ZERO
	model.pass_turn()
	return model

func run() -> void:
	items()
	damage_aim()
	movement()
	sea_of_hero_terrain_block()
	matches()
	finish("CPU TACTICS CHECKS")

func items() -> void:
	var model = cpu_first(["energy_up_1", "energy_up_2", "dual", "power_up", "blood"])
	check(model.active == Match.CPU and model.can_act(Match.CPU), "Fixture hands the turn to the CPU")
	var cpu: Dictionary = model.actors[Match.CPU]
	check(Tactics.heal_slot(model) == -1, "Healthy CPU does not heal")
	cpu.hp = int(cpu.max_hp * 0.45)
	check(Tactics.heal_slot(model) == 1, "Large heal when it is not wasted")
	cpu.hp = int(cpu.max_hp * 0.8)
	check(Tactics.heal_slot(model) == -1, "No heal above 70% energy")
	cpu.hp = int(cpu.max_hp * 0.68)
	check(Tactics.heal_slot(model) == 1, "At 68% the 30% heal is not wasted")
	cpu.hp = int(cpu.max_hp * 0.5)
	check(Tactics.heal_slot(model) == 1, "Half energy takes the 30% heal")
	model.weather.queue[0].type = "ignorance"
	check(Tactics.heal_slot(model) == -1, "Ignorance locks CPU items too")
	model.weather.queue[0].type = "wind"
	var actions := Actions.new(model, Match.CPU, Match.Config.CPU)
	var state: int = model.rng.state
	check(actions.use_item(Tactics.heal_slot(model)) and int(cpu.hp) > int(cpu.max_hp * 0.5), "CPU heal goes through TurnActions")
	check(model.rng.state == state, "Choosing and using a heal draws no RNG")
	check(Tactics.heal_slot(model) == -1 and Tactics.attack_slot(model, {"weapon": 0, "score": -20.0}) == -1, "One item per turn for the CPU")

	model = cpu_first(["dual", "power_up", "blood"])
	var hit := {"angle": 45.0, "power": 60.0, "weapon": 0, "score": -15.0}
	check(Tactics.attack_slot(model, hit) == 0, "Predicted hit takes Dual first")
	check(Tactics.attack_slot(model, {"weapon": 0, "score": 80.0}) == -1, "A predicted miss takes no shot item")
	check(Tactics.attack_slot(model, {"weapon": 0, "score": 25.0, "hit": true}) == 0, "A shot that touches the mobile off-centre still takes Dual")
	check(Tactics.attack_slot(model, {"weapon": 2, "score": -20.0}) == -1, "SS plan keeps its SS: no turn item")
	check(Tactics.attack_slot(model, {}) == -1, "Stale plan takes no item")
	model.actors[Match.CPU].items[0].used = true
	model.actors[Match.CPU].items[1].used = true
	check(Tactics.attack_slot(model, hit) == 2, "Blood while healthy")
	model.actors[Match.CPU].hp = int(model.actors[Match.CPU].max_hp * 0.5)
	check(Tactics.attack_slot(model, hit) == -1, "No Blood when low")
	model = cpu_first(["teleport", "team_teleport", "change_wind", "bunge_shot"])
	check(Tactics.attack_slot(model, hit) == -1 and Tactics.heal_slot(model) == -1, "Teleport, Team Teleport, Change Wind and Bunge stay unused")
	var player = cpu_first(["dual"])
	player.pass_turn()
	check(player.active == Match.PLAYER and Tactics.attack_slot(player, hit) == -1 and Tactics.heal_slot(player) == -1, "Tactics never act for the local pilot")

	model = cpu_first(["dual"])
	actions = Actions.new(model, Match.CPU, Match.Config.CPU)
	var plan: Dictionary = model.choose_cpu_shot()
	check(plan.has("score") and is_finite(float(plan.score)), "Planner reports the score of its choice")
	if float(plan.score) <= Tactics.HIT_SCORE:
		check(actions.use_item(Tactics.attack_slot(model, plan)) and actions.fire(plan.angle, plan.power, plan.weapon), "Shot item then the planned shot")
		check(model.events.any(func(e): return e.type == "fire" and e.item == "dual"), "The fired shot carries Dual")

## ADR-189: Trico on the flat arena. 50°/64 lands closer but outside the bright
## arc (80%); 40°/72 lands inside it and hurts more.
const CLOSER := [50, 64]
const STRONGER := [40, 72]

func trico_first(difficulty: int):
	var model = Match.new()
	model.start(2, difficulty, 7, "", "original", null, [], [], [], Match.PLAYER, 5)
	model.weather.wind_force = 0
	model.weather.columns.clear()
	model.weather.queue[0].type = "wind"
	model.wind = Vector2.ZERO
	model.pass_turn()
	model.actors[Match.CPU].items = [{"id": "dual", "used": false}]
	return model

func energy(model, index: int) -> float:
	return float(model.actors[index].hp) + float(model.actors[index].shield)

func damage_aim() -> void:
	for difficulty in 3:
		var model = trico_first(difficulty)
		var plan: Dictionary = Tactics.begin_aim(model)
		plan.weapon = 0
		plan.best_score = INF
		for cell in [CLOSER, STRONGER]:
			CpuPlanner.score(plan, cell[0], float(cell[1]))
		var expected: Array = CLOSER if difficulty == 0 else STRONGER
		check(int(plan.best.angle) == expected[0], "Level %d aims for %s" % [difficulty, "the closest impact" if difficulty == 0 else "the most damage"])
		check(Tactics.attack_slot(model, {"weapon": 0, "score": -90.0, "hit": false}) == -1, "Level %d: damage without touching the mobile takes no shot item" % difficulty)
	for cell in [CLOSER, STRONGER]:
		var model = trico_first(2)
		var predicted: Dictionary = model.predict_shot(Match.CPU, cell[0], cell[1], 0)
		var before := energy(model, Match.PLAYER)
		model.fire(cell[0], cell[1], 0)
		for frame in 1200:
			model.tick(1.0 / 60.0)
			if model.phase != Match.PHASE_FLIGHT:
				break
		var dealt := before - energy(model, Match.PLAYER)
		check(dealt > 0.0 and is_equal_approx(float(predicted.get("damage", 0.0)), dealt), "Predicted damage is the real one at %d degrees" % cell[0])
	var hurt = trico_first(2)
	check(float(hurt.predict_shot(Match.CPU, 50, 0, 0).get("damage", 0.0)) < 0.0, "Damage to the shooter counts against the shot")
	for difficulty in [1, 2]:
		var model = trico_first(difficulty)
		var move: Dictionary = Tactics.begin_move(model)
		move.candidates.resize(1)
		Tactics.search_move(move)
		check((float(move.scores[0]) < -20.0) == (difficulty == 2), "Only the accurate CPU compares spots by damage (level %d)" % difficulty)

func movement() -> void:
	check(Tactics.choose([100.0, 90.0, 20.0]) == 2, "Walk when a spot gains enough")
	check(Tactics.choose([50.0, 48.0]) == 0, "Small gains keep the CPU in place")
	check(Tactics.choose([-5.0, -20.0]) == 1, "A clearly better hit is worth a walk")
	check(Tactics.choose([10.0]) == 0, "A good spot needs no walk")

	var model = cpu_first([])
	var before: Array = model.actors.duplicate(true)
	var events: Array = model.events.duplicate(true)
	var state: int = model.rng.state
	var budget: float = model.movement_left
	var plan: Dictionary = Tactics.begin_move(model)
	check(not plan.is_empty() and plan.candidates.size() >= 2, "Reachable spots are sampled on both sides")
	check(model.cpu_thinking, "Turn clock stays frozen during the move search")
	var limit := true
	for candidate in plan.candidates:
		limit = limit and float(candidate.moved) <= budget + 0.01
	check(limit, "Sampled spots respect the movement budget")
	Tactics.search_move(plan)
	check(plan.scores.size() >= 1 and int(plan.best) >= 0 and int(plan.best) < plan.candidates.size(), "Move search picks a sampled spot")
	var target: float = Tactics.finish_move(model, plan)
	check(not model.cpu_thinking, "Finishing the move search releases the clock")
	check(model.actors == before and model.events == events and model.rng.state == state and is_equal_approx(model.movement_left, budget), "Sampling leaves the live match intact")
	# Force a walk: the live CPU moves through TurnActions within budget.
	var actions := Actions.new(model, Match.CPU, Match.Config.CPU)
	var start_x := float(model.actors[Match.CPU].pos.x)
	var goal := start_x - budget * 0.5 if is_nan(target) else target
	Tactics.walk(model, actions, goal)
	var walked := absf(float(model.actors[Match.CPU].pos.x) - start_x)
	check(walked > 1.0 and walked <= budget + 0.01 and model.movement_left >= 0.0, "Walk spends the shared budget")
	check(model.rng.state == state and model.active == Match.CPU and model.can_act(Match.CPU), "Walking keeps the turn and the RNG")
	Tactics.walk(model, actions, start_x - 10000.0)
	check(model.movement_left <= 0.01, "Walk stops when the budget runs out")

	model.start(2, 1, 7, "", "original", null, [])
	model.pass_turn()
	var stale: Dictionary = Tactics.begin_move(model)
	model.start(2, 1, 7, "", "original", null, [])
	model.pass_turn()
	Tactics.search_move(stale)
	check(is_nan(Tactics.finish_move(model, stale)), "A move search from another session is dropped")
	model.mode = "jewel"
	check(Tactics.begin_move(model).is_empty(), "JEWEL keeps the stationary CPU")

	# Miramo seed 85 (probe 20/12/2026): from its spawn the CPU's best S1
	# lands about 100 px off; 90 px to the left it hits. It must walk there.
	model = Match.new()
	model.start(2, 1, 85, Maps.DEFAULT, "original", null, [])
	if model.active == Match.PLAYER:
		model.pass_turn()
	var probe: Dictionary = Tactics.begin_move(model)
	Tactics.search_move(probe)
	check(int(probe.best) != 0 and float(probe.scores[int(probe.best)]) + Tactics.MOVE_GAIN <= float(probe.scores[0]), "A poor spot makes the CPU pick a better one")
	var walk_to: float = Tactics.finish_move(model, probe)
	var from_x := float(model.actors[model.active].pos.x)
	Tactics.walk(model, Actions.new(model, model.active, Match.Config.CPU), walk_to)
	check(absf(float(model.actors[model.active].pos.x) - walk_to) < 2.0 and float(model.actors[model.active].pos.x) < from_x, "The CPU walks to the chosen spot")
	var after: Dictionary = model.choose_cpu_shot()
	check(float(after.score) < float(probe.scores[0]), "Aim from the new spot beats the old spot")

## ADR-191: CPU shots on sea_of_hero_a cannot tunnel through the central sword tip.
func sea_of_hero_terrain_block() -> void:
	var model = Match.new()
	model.start(4, 2, 7, "sea_of_hero_a", "original", null, [], [], [], Match.PLAYER, 4)
	model.actors[Match.PLAYER].pos = Vector2(122.0, model.terrain.surface_at(122.0, 0.0) - model.stance_of(Match.PLAYER))
	model.actors[Match.CPU].pos = Vector2(1004.0, model.terrain.surface_at(1004.0, 0.0) - model.stance_of(Match.CPU))
	model.actors[Match.CPU].facing = -1
	model.stamp_tilt()
	model.pass_turn()
	model.weather.wind_force = 0
	model.weather.columns.clear()
	model.weather.queue = [{"type": "wind", "extra": 0}]
	model.wind = Vector2.ZERO
	model.events.clear()
	var predicted: Dictionary = model.predict_shot(Match.CPU, 10.0, 76.0, 0)
	check(bool(predicted.get("hit", false)) and float(predicted.position.x) >= 770.0 and float(predicted.position.x) <= 840.0, "ADR-191 predicted CPU shot stops on sea_of_hero central sword (%s)" % str(predicted.get("position")))
	check(model.fire(10.0, 76.0, 0), "CPU fires blocked sea_of_hero shot")
	var impact := Vector2.INF
	for _frame in 120:
		model.advance_projectiles(0.05)
		for event in model.events:
			if event.type == "explosion":
				impact = Vector2(event.position)
				break
		model.events.clear()
		if impact != Vector2.INF or model.phase != Match.PHASE_FLIGHT:
			break
	check(impact.x >= 770.0 and impact.x <= 840.0 and Vector2(predicted.position).is_equal_approx(impact), "ADR-191 live CPU shot stops on central sword matching prediction (%s)" % str(impact))
	check(int(model.actors[Match.PLAYER].hp) == int(model.actors[Match.PLAYER].max_hp), "ADR-191 player behind the central sword takes no damage")

func matches() -> void:
	# One short match (twice, for determinism) on Miramo with CPU tactics against a planner-only pilot.
	var moved := 0
	var used := 0
	for seed_value in [12]:
		var results: Array = []
		for repeat in 2:
			var model = Match.new()
			model.start(1 if seed_value % 2 else 2, 2, seed_value, Maps.DEFAULT, "original", null, [], [], [], Match.RANDOM_OPENING)
			model.actors[Match.CPU].items = []
			for id in Items.DEFAULT_LOADOUT:
				model.actors[Match.CPU].items.append({"id": id, "used": false})
			var shots := 0
			for frame in range(50000):
				if model.phase == Match.PHASE_FINISHED or shots > 120:
					break
				if model.phase == Match.PHASE_AIM:
					if model.is_cpu(model.active):
						var x := float(model.actors[model.active].pos.x)
						var fired: Dictionary = Tactics.play_turn(model, Actions.new(model, model.active, Match.Config.CPU))
						if fired.is_empty():
							break
						moved += 1 if not is_equal_approx(x, float(model.actors[Match.CPU].pos.x)) else 0
						used += 1 if int(fired.item) >= 0 else 0
					else:
						var shot: Dictionary = model.choose_cpu_shot()
						model.fire(shot.angle, shot.power, shot.weapon)
					shots += 1
				model.tick(1.0 / 30.0)
				var item_events: Array = model.events.filter(func(e): return e.type == "item")
				used += 1 if item_events.any(func(e): return Items.definition(e.item).has("effect")) else 0
				model.events.clear()
			check(model.phase == Match.PHASE_FINISHED, "Match with CPU tactics reaches a result (seed %d)" % seed_value)
			results.append([model.winner, model.actors[0].hp, model.actors[1].hp, model.actors[1].pos, shots])
		check(results[0] == results[1], "Same seed gives the same CPU tactics match (seed %d)" % seed_value)
		print("CPU TACTICS seed=", seed_value, " result=", results[0])
	check(used > 0, "CPU used items over the matches")
	check(moved > 0, "CPU walked in at least one turn of a regular match")
	print("CPU TACTICS walks=", moved, " items=", used)
