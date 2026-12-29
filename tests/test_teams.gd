extends "res://tests/support/suite.gd"
## Team matches up to 4×4: seats, order, standing, rewards and spawns.
const Model = preload("res://scripts/match.gd")
const Config = preload("res://scripts/match_config.gd")
const Actions = preload("res://scripts/turn_actions.gd")
const Maps = preload("res://scripts/maps.gd")
const MapChoice = preload("res://scripts/map_choice.gd")

func setup(size: int, mode: String = "solo", items: Array = [], map: String = "") -> Dictionary:
	var pilots: Array = []
	var teams: Array = []
	for seat in size * 2:
		pilots.append(Config.participant(Model.PLAYABLE_VEHICLES[seat], Config.LOCAL, {"name": "P%d" % seat, "items": items}))
		teams.append(seat % 2)
	return Config.resolve_teams(pilots, teams, {"seed": 46, "mode": mode, "map_id": map})

func start(size: int, mode: String = "solo", items: Array = []):
	var model := Model.new()
	check(model.start_config(setup(size, mode, items)), "%dvs%d starts" % [size, size])
	return model

func settle(model) -> void:
	var turn: int = model.total_turns
	for frame in 3000:
		model.tick(Model.Combat.STEP)
		if model.phase == Model.PHASE_FINISHED or (model.phase == Model.PHASE_AIM and model.total_turns != turn):
			return
	check(false, "Shot resolves in bounded time")

func check_configuration() -> void:
	var pilot := Config.participant(2, Config.LOCAL)
	check(Config.resolve_teams([pilot, pilot], [0, 0], {}).is_empty(), "Both teams need a pilot")
	check(Config.resolve_teams([pilot, pilot], [0], {}).is_empty(), "Each pilot needs a team")
	var crowd: Array = []
	crowd.resize(6)
	crowd.fill(pilot)
	check(Config.resolve_teams(crowd, [0, 0, 0, 0, 0, 1], {}).is_empty(), "A team holds four pilots")
	check(not Config.resolve_teams([pilot, pilot, pilot], [0, 1, 0], {"seed": 1, "map_id": ""}).is_empty(), "Uneven teams are valid")

func check_order() -> void:
	for size in [2, 3, 4]:
		var model = start(size)
		check(model.actors.size() == size * 2 and model.next_command.size() == size * 2, "Every seat has an actor")
		var seen: Array = []
		for turn in size * 2:
			seen.append(model.active)
			check(not Actions.new(model, (model.active + 1) % (size * 2)).pass_turn(), "Only the active seat acts")
			check(Actions.new(model, model.active).pass_turn(), "Active seat passes")
		seen.sort()
		check(seen == range(size * 2), "Everyone plays once before anyone repeats: %s" % str(seen))
		check(model.current_order().size() == size * 2, "Queue lists all seats")

func check_knockout() -> void:
	var model = start(2)
	model.kill_by_fall(1)
	check(not model.check_end() and model.phase == Model.PHASE_AIM, "One knockout does not finish a 2vs2")
	for turn in 8:
		check(model.active != 1, "A fallen pilot gets no turn")
		model.pass_turn()
	check(int(model.actors[1].hp) == 0, "Regeneration never revives")
	check(not model.current_order().any(func(entry): return entry.actor == 1), "Queue drops the fallen pilot")
	var turn: int = model.total_turns
	var falling: int = model.active
	model.kill_by_fall(falling)
	model.tick(Model.Combat.STEP)
	if falling == 3:
		check(model.phase == Model.PHASE_FINISHED and model.winner == 0, "Second knockout ends it")
	else:
		check(model.total_turns == turn + 1 and model.active != falling, "Falling on the own turn hands it over")
		model.kill_by_fall(3)
		model.tick(Model.Combat.STEP)
		check(model.phase == Model.PHASE_FINISHED and model.winner == 0, "Last team standing wins")
	check(model.won(0) and model.won(2) and not model.won(1), "Whole team wins, even its fallen pilot")

func check_shots() -> void:
	# Seat 2 shares the team of seat 0: the shot hurts it, as gold of an ally.
	var model = start(2)
	var shooter: int = model.active
	var ally := (shooter + 2) % 4
	model.shot_actor = shooter
	model.shot_gold = Model.GoldTracker.begin(model, 45.0, 50.0, 0)
	var first: int = model.events.size()
	model.deal_damage(ally, 40)
	model.collect_gold_damage(first, model.actors[ally].pos, {})
	check(model.shot_gold.ally_damage == 40 and model.shot_gold.enemy_damage == 0, "Ally damage is not credited as enemy damage")
	first = model.events.size()
	model.deal_damage((shooter + 1) % 4, 40)
	model.collect_gold_damage(first, model.actors[(shooter + 1) % 4].pos, {})
	check(model.shot_gold.enemy_damage == 40, "Enemy damage is credited")
	model = start(4)
	for turn in 8:
		check(Actions.new(model, model.active).fire(60.0, 45.0, 0), "Seat %d fires" % model.active)
		settle(model)
	check(model.total_turns >= 9, "4vs4 keeps going through a full round of shots")

func check_movement() -> void:
	var model = start(2)
	var active: int = model.active
	var near := (active + 1) % 4
	model.actors[near].pos = model.actors[active].pos + Vector2(30, 0)
	var x := float(model.actors[active].pos.x)
	model.move_actor(1.0, 0.2)
	check(is_equal_approx(model.actors[active].pos.x, x), "A close mobile blocks the way")
	model.move_actor(-1.0, 0.2)
	check(model.actors[active].pos.x < x, "Walking apart is allowed")

func check_team_teleport() -> void:
	var model = start(3, "solo", ["team_teleport"])
	var active: int = model.active
	var allies: Array = range(6).filter(func(seat): return seat != active and seat % 2 == active % 2)
	model.actors[allies[0]].hp = 200
	model.actors[allies[1]].hp = 100
	var mine: float = model.actors[active].pos.x
	var other: float = model.actors[allies[1]].pos.x
	check(model.use_item(0), "Team Teleport is accepted")
	check(is_equal_approx(model.actors[active].pos.x, other) and is_equal_approx(model.actors[allies[1]].pos.x, mine), "Trades places with the most injured ally")

func check_jewel() -> void:
	var model = start(4, "jewel")
	check(model.jewel_state.teams == [0, 1, 0, 1, 0, 1, 0, 1], "JEWEL points go to the seat's team")
	model.jewel_state.scores = [40, 100]
	check(model.check_end() and model.winner == 1 and model.won(7), "Team score decides")

func check_replay() -> void:
	var results: Array = []
	for copy in 2:
		var model := Model.new()
		model.start_config(setup(4, "solo", ["dual"], Maps.DEFAULT))
		for turn in 6:
			model.move_actor(1.0, 0.3)
			model.fire(50.0 + turn, 60.0, turn % 2)
			settle(model)
		results.append([model.actors, model.active, model.clock, model.rng.state, model.events, model.terrain.native_cells])
	check(results[0] == results[1], "Same commands give the same 4vs4")

func check_spawns() -> void:
	for id in Maps.available_ids():
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var context := MapChoice.resolve(id, rng, 8)
		check(not context.is_empty() and context.spawns.size() == 8, "%s seats eight" % id)
		if context.is_empty():
			continue
		var model := Model.new()
		check(model.start_config(setup(4, "solo", [], id)), "%s starts 4vs4" % id)
		model.tick(Model.Combat.STEP * 4.0)
		check(model.actors.all(func(actor): return int(actor.hp) > 0), "%s: nobody starts over the abyss" % id)
		var columns := {}
		for actor in model.actors:
			columns[int(actor.pos.x)] = true
		check(columns.size() == 8, "%s: distinct places" % id)

func run() -> void:
	check_configuration()
	check_order()
	check_knockout()
	check_shots()
	check_movement()
	check_team_teleport()
	check_jewel()
	check_replay()
	check_spawns()
	finish("TEAMS CHECKS")
