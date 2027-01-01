extends "res://tests/support/suite.gd"
## Controlled components, not volley totals. See SHOT_IMPACTS.md for PE inputs.
const Match = preload("res://scripts/match.gd")
const Shared = preload("res://scripts/aduka_combat.gd")
const Lightning = preload("res://scripts/lightning_combat.gd")
const Flight = preload("res://scripts/classic_flight.gd")
const Attributes = preload("res://scripts/player_attributes.gd")

func arena(vehicle: int, target: int = 2):
	var model = Match.new()
	model.start(vehicle, 1, 42, "", "original", null, [], [], [], 0, target)
	model.weather.columns.clear()
	model.weather.queue = [{"type":"wind"}]
	model.weather.thor.active = false
	model.terrain.native_cells.fill(0)
	model.terrain.cells.fill(0)
	model.actors[0].pos = Vector2(100, 400)
	model.actors[1].pos = Vector2(500, 400)
	model.actors[1].tilt = 0.0
	model.events.clear()
	return model

func impact(model, shell: Dictionary, offset := Vector2i.ZERO) -> int:
	var target: Dictionary = model.actors[1]
	target.hp = 10000
	target.shield = 0
	target.native_resistance = [0,0,0,0]
	model.explode(Vector2(Shared.center(target) + offset), 1, shell)
	return 10000 - int(target.hp)

func run() -> void:
	# Bigfoot vulnerability 100. Attack mask 2 subtracts four, mask 1 adds four.
	var centers := {1:[200,186,380], 2:[86,70,92], 3:[192,336,345], 4:[210,236,280],
		5:[200,150], 6:[243,113,336], 7:[90], 9:[187,249,0], 11:[211,297,336],
		12:[220,215,288], 13:[197,97,27], 14:[290,200], 16:[158]}
	for vehicle in centers:
		var model = arena(vehicle)
		for weapon in centers[vehicle].size():
			# 35 degrees is inside every full-power zone (ADR-186).
			var shell: Dictionary = model.shot_shells(0, 35, 50, weapon)[0]
			var expected: int = centers[vehicle][weapon]
			var actual := impact(model, shell)
			check(actual == expected, "PE center %d/%d expected %d got %d" % [vehicle, weapon, expected, actual])
			check(impact(model, shell, Vector2i(0, 100)) == 0, "Outside %d/%d" % [vehicle, weapon])
	var trico = arena(5, 7)
	var shot: Dictionary = trico.shot_shells(0, 30, 50, 1)[0]
	check(impact(trico, shot, Vector2i(-1,11)) == 85, "Trico T2 near Raon, PE control at (499,479)")
	for attack in [-50, 50]:
		trico.actors[0].attributes[Attributes.ATTACK] = attack
		for part in trico.shot_shells(0, 30, 50, 1):
			check(part.damage == 150 + attack, "Trico T2 divides only the bonus by three")
	var special = arena(5, 4)
	var carrier: Dictionary = special.shot_shells(0, 30, 50, 2)[0]
	check(impact(special, carrier) == 0 and carrier.trico_ss_tick == 0, "Trico SS guide only starts the delayed blasts")
	var offsets := [Vector2i(2,12), Vector2i(-10,61), Vector2i(29,13), Vector2i(22,14),
		Vector2i(25,34), Vector2i(33,46), Vector2i(3,51), Vector2i(-10,49)]
	for force in [0,20,100]:
		var child: Dictionary = special.shot_shells(0, 30, 50, 2)[0]
		child.child = true
		child.native_force = force
		for i in offsets.size():
			check(impact(special, child, offsets[i]) == [74,0,33,45,0,0,0,0][i],
				"Trico SS independent child %d, carrier Force %d" % [i,force])
	var dragon = arena(14)
	var guide: Dictionary = dragon.shot_shells(0, 30, 50, 2)[0]
	check(impact(dragon, guide) == 0 and dragon.projectiles.size() == 5, "Dragon SS has no sixth blast")
	check(impact(dragon, dragon.projectiles[0]) == 160, "Dragon SS child")
	var turtle = arena(12)
	var parent: Dictionary = turtle.shot_shells(0, 30, 50, 2)[0]
	parent.ss_state = "split"
	Flight.burst(turtle, parent, Vector2(500,300), Vector2.DOWN)
	check(turtle.projectiles.size() == 6, "Turtle split count")
	for part in turtle.projectiles:
		check(impact(turtle, part) == 201, "Turtle child 300 * 70% then 96%")
	test_satellites()
	test_mines()
	test_transform()
	test_force()
	finish("SHOT IMPACT CHECKS")

func test_satellites() -> void:
	var powers := {10:[238,176,146], 15:[152,137,132]}
	for id in powers:
		for weapon in 3:
			var model = arena(id)
			model.actors[0].attributes[Attributes.ATTACK] = 16
			var guide: Dictionary = model.shot_shells(0, 30, 50, weapon)[0]
			check(impact(model,guide) == 0, "Satellite guide %d/%d" % [id,weapon])
			for tick in 200:
				model.advance_battle_effects()
				if not model.projectiles.is_empty():
					break
			check(not model.projectiles.is_empty(), "Satellite fires %d/%d" % [id,weapon])
			for child in model.projectiles:
				check(impact(model,child) == powers[id][weapon], "Satellite child %d/%d" % [id,weapon])

func test_mines() -> void:
	for weapon in [1,2]:
		var model = arena(7)
		model.actors[0].attributes[Attributes.ATTACK] = 10
		var mine: Dictionary = model.shot_shells(0, 30, 50, weapon)[0]
		check(impact(model,mine,Vector2i(0,10)) == 0 and model.mines.size() == 1, "Planting has no explosion")
		model.mines[0].owner = 1
		Flight._detonate_mine(model,0)
		check(10000 - model.actors[1].hp == (215 if weapon == 1 else 430), "Mine retains the planter's bonus")

func test_transform() -> void:
	var model = arena(4)
	var shot: Dictionary = model.shot_shells(0, 30, 50, 2)[0]
	shot.age = shot.transform_at
	Flight.open_shell(shot)
	check(shot.damage == 280 and shot.impact_dimension == 70, "Armor keeps normal cells during change")
	for tick in 20:
		Flight.hold(shot,0.05)
	check(shot.damage == 560 and shot.impact_dimension == 84, "Armor scales its cells just once")
	check(impact(model,shot) == 560, "Transformed Armor SS retains full power")

func test_force() -> void:
	var model = arena(3)
	var shot: Dictionary = model.shot_shells(0, 30, 50, 0)[0]
	model.weather.add_column("force",shot.pos.x,1.0)
	model.apply_weather_contact(shot)
	check(shot.native_force == 20 and shot.damage == 200, "First Force contact keeps power separate")
	for tick in 20:
		model.apply_weather_contact(shot)
	check(shot.native_force == 100 and impact(model,shot) == 288, "Nak Force caps at 100, applied as +50%")
	var electric = arena(8)
	for weapon in 3:
		var source: Dictionary = electric.shot_shells(0, 30, 50, weapon)[0]
		source.native_force = 100
		electric.actors[1].hp = 1000
		Lightning.blast(electric,source,Shared.center(electric.actors[1]),weapon)
		check(electric.actors[1].hp == 761, "Lightning blast selects SS without parent Force")
		check(electric.events.any(func(event): return event.type == "explosion" and event.radius == 20.0), "Lightning diameter 40")
		electric.events.clear()
