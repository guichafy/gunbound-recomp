extends "res://tests/support/suite.gd"
## Shield, aim zone, items and Health against the pinned PE (REQ-TURN-1..4, ADR-186).
## The fixture comes from tests/tools/turn_rules_oracle; no value is from the port.
const Match = preload("res://scripts/match.gd")
const Mobiles = preload("res://scripts/mobiles.gd")
const Items = preload("res://scripts/items.gd")
const Shared = preload("res://scripts/aduka_combat.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Snapshot = preload("res://scripts/flight_snapshot.gd")
const MatchState = preload("res://scripts/net/match_state.gd")
const Impact = preload("res://scripts/shot_impact.gd")
const Probe = preload("res://tests/tools/shot_damage_audit/probe.gd")
const HudArt = preload("res://scripts/hud_art.gd")
const FIXTURE := "res://tests/fixtures/turn_rules_native.json"
var native: Dictionary

func run() -> void:
	native = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	test_health_attribute()
	test_shield_on_own_turn()
	test_no_health_per_turn()
	test_emp_pause()
	test_network_state()
	test_zones()
	test_zone_art()
	test_range_art()
	test_zone_damage()
	test_zone_prediction()
	test_item_percent()
	test_healing_items()
	test_bunge()
	finish("TURN RULES CHECKS")

func arena(vehicle: int, target: int = 2, items: Array = [], gear: Array = []):
	var model = Match.new()
	model.start(vehicle, 1, 42, "", "original", null, items, [], gear, 0, target)
	model.weather.columns.clear()
	model.weather.queue = [{"type": "wind"}]
	model.weather.thor.active = false
	model.weather.wind_force = 0
	model.wind = Vector2.ZERO
	model.terrain.native_cells.fill(0)
	model.terrain.cells.fill(0)
	model.actors[0].pos = Vector2(100, 400)
	model.actors[1].pos = Vector2(500, 400)
	model.actors[1].tilt = 0.0
	model.events.clear()
	return model

func points(index: int, value: int) -> Array:
	var gear := [0, 0, 0, 0, 0, 0, 0, 0]
	gear[index] = value
	return gear

## HP lost by the target when `shell` explodes at its centre plus `offset`.
func hit(model, shell: Dictionary, offset := Vector2i.ZERO) -> int:
	var target: Dictionary = model.actors[1]
	target.hp = 10000
	target.shield = 0
	target.native_resistance = [0, 0, 0, 0]
	model.explode(Vector2(Shared.center(target) + offset), 1, shell.duplicate(true))
	return 10000 - int(target.hp)

func test_health_attribute() -> void:
	for id in native.health:
		for value in native.health[id]:
			var model = arena(int(id), 2, [], [points(Attributes.HEALTH, int(value))])
			check(int(model.actors[0].max_hp) == int(native.health[id][value]),
				"Mobile %s with Health %s has %d HP, got %d" % [id, value, native.health[id][value], model.actors[0].max_hp])

func test_shield_on_own_turn() -> void:
	for row in native.turn:
		var model = arena(2, int(row[0]), [], [[], points(Attributes.REGEN, int(row[2]))])
		var actor: Dictionary = model.actors[1]
		actor.hp = 300
		actor.shield = int(row[1])
		model.active = 0
		model.begin_turn()
		check(int(actor.shield) == int(row[1]), "Mobile %d keeps its shield on the opponent's turn, got %d" % [row[0], actor.shield])
		model.active = 1
		model.begin_turn()
		# Declared difference: the client lets negative gear take the shield below 0.
		check(int(actor.shield) == maxi(0, int(row[3])), "Own turn %s gives shield %d, got %d" % [row, maxi(0, int(row[3])), actor.shield])

func test_no_health_per_turn() -> void:
	for id in Mobiles.PLAYABLE:
		var model = arena(2, id)
		model.actors[1].hp = 300
		for turn in 4:
			model.active = turn % 2
			model.begin_turn()
		check(int(model.actors[1].hp) == 300, "Mobile %d does not heal at the start of a turn, got %d" % [id, model.actors[1].hp])

func test_emp_pause() -> void:
	for shield in [220, 0]:
		var model = arena(1, 1)
		var target: Dictionary = model.actors[1]
		var emp: Dictionary = model.shot_shells(0, 30, 50, 2)[0]
		target.hp = 10000
		target.shield = shield
		model.explode(Vector2(Shared.center(target)), 1, emp)
		target.hp = 300
		for step in native.emp.size():
			model.active = 0
			model.begin_turn()
			var before := int(target.shield)
			model.active = 1
			model.begin_turn()
			check(before == (0 if step == 0 else int(native.emp[step - 1][0])), "The opponent's turn neither charges nor spends the EMP pause")
			check(int(target.shield) == int(native.emp[step][0]), "EMP on shield %d, own turn %d: shield %d, got %d" % [shield, step + 1, native.emp[step][0], target.shield])
	var far = arena(1, 1)
	far.actors[1].shield = 100
	far.explode(Vector2(Shared.center(far.actors[1])) + Vector2(0, 400), -1, far.shot_shells(0, 30, 50, 2)[0])
	far.active = 1
	far.begin_turn()
	check(int(far.actors[1].shield) == 130, "An EMP out of range does not pause the shield")

func test_network_state() -> void:
	var host = arena(1, 1)
	var guest = arena(1, 1)
	host.explode(Vector2(Shared.center(host.actors[1])), 1, host.shot_shells(0, 30, 50, 2)[0])
	guest.explode(Vector2(Shared.center(guest.actors[1])), 1, guest.shot_shells(0, 30, 50, 2)[0])
	check(MatchState.signature(host) == MatchState.signature(guest), "Equal matches have equal signatures")
	check(int(guest.actors[1].get("shield_pause", -1)) == 4, "The EMP records four paused turns")
	guest.actors[1]["shield_pause"] = 0
	check(MatchState.signature(host) != MatchState.signature(guest), "The signature sees a different EMP pause")

func test_zones() -> void:
	for id in native.zones:
		var model = arena(int(id))
		for weapon in 3:
			var zone: Array = native.zones[id][weapon]
			var limits: Vector2 = Mobiles.aim_limits(int(id), weapon)
			var wrong: Array = []
			for angle in range(int(limits.x), int(limits.y) + 1):
				model.shot_shells(0, angle, 50, weapon)
				if bool(model.actors[0].get("true_aim", true)) != (angle >= int(zone[0]) and angle <= int(zone[1])):
					wrong.append(angle)
			check(wrong.is_empty(), "Mobile %s weapon %d is at full power in %s; wrong at %s" % [id, weapon, zone, wrong])

## The player must see the zone: full green inside it, half outside,
## on every sheet with both parts.
func test_zone_art() -> void:
	var hud = HudArt.new()
	for id in Mobiles.PLAYABLE:
		for weapon in 3:
			var model = arena(id)
			var image: Image = load("res://assets/openbound/hud/" + hud.crosshair_name(model, 0, weapon)).get_image()
			if image.is_compressed():
				image.decompress()
			var zone: Array = native.zones[str(id)][weapon]
			var limits: Vector2 = Mobiles.aim_limits(id, weapon)
			if limits == Vector2(zone[0], zone[1]):
				continue
			var wrong: Array = []
			for angle in range(int(limits.x) + 2, int(limits.y) - 1):
				if mini(absi(angle - int(zone[0])), absi(angle - int(zone[1]))) < 2:
					continue
				var shown := drawn(image, HudArt.wedge_sectors(id, weapon), angle)
				if absi(shown - (100 if angle > int(zone[0]) and angle < int(zone[1]) else 50)) > 3:
					wrong.append([angle, shown])
			check(wrong.is_empty(), "The aim sheet of mobile %d weapon %d shows the zone %s; wrong at %s" % [id, weapon, zone, wrong])

## The arc on screen is the legal aim of every shot, in both graphics modes.
func test_range_art() -> void:
	var hud = HudArt.new()
	for folder in ["res://assets/openbound/hud/%s.png", "res://assets/hd/beta/art/openbound/hud/%s.webp"]:
		for id in Mobiles.PLAYABLE:
			var model = arena(id)
			for weapon in 3:
				# The new sheets are imported as images, the classic ones as textures.
				var sheet = load(folder % hud.crosshair_name(model, 0, weapon).get_basename())
				var image: Image = sheet if sheet is Image else sheet.get_image()
				if image.is_compressed():
					image.decompress()
				var limits: Vector2 = Mobiles.aim_limits(id, weapon)
				var wrong: Array = []
				for angle in range(0, 91):
					# One degree of raster at the ends, as in test_hud.
					if mini(absi(angle - int(limits.x)), absi(angle - int(limits.y))) < 2:
						continue
					if (drawn(image, HudArt.wedge_sectors(id, weapon), angle) > 25) != (angle > limits.x and angle < limits.y):
						wrong.append(angle)
				check(wrong.is_empty(), "%s covers the legal aim %s; wrong at %s" % [folder % hud.crosshair_name(model, 0, weapon).get_basename(), limits, wrong])

## Opacity that draw_crosshair shows at a local angle.
func drawn(image: Image, sectors: Array, angle: float) -> int:
	var opacity := 1.0 if sectors.is_empty() else 0.0
	var turn := 0.0
	for sector: Vector4 in sectors:
		if angle >= sector.x and angle <= sector.y:
			opacity = sector.z
			turn = sector.w
	var scale := image.get_width() / 83.0
	return int(opacity * image.get_pixelv(scale * (Vector2(41.5, 41.5) - 32.0 * Vector2.from_angle(deg_to_rad(angle - turn)))).a8)

## The same shell inside and outside the zone. 80% enters before the other passes.
func test_zone_damage() -> void:
	for row in [[2, 0, 30, 20], [2, 1, 30, 40], [3, 0, 30, 10], [3, 1, 30, 50], [4, 0, 30, 10], [4, 1, 30, 50],
			[5, 0, 30, 10], [5, 1, 30, 50], [6, 0, 45, 20], [6, 1, 45, 80], [6, 2, 45, 90], [11, 0, 45, 20], [11, 1, 45, 70],
			[13, 0, 45, 30], [13, 1, 45, 60]]:
		var model = arena(row[0], 2)
		var inside := hit(model, model.shot_shells(0, row[2], 50, row[1])[0])
		var outside := hit(model, model.shot_shells(0, row[3], 50, row[1])[0])
		check(inside > 0 and absi(outside - int(inside * 0.8)) <= 1, "Mobile %d weapon %d: %d inside, %d outside the zone" % [row[0], row[1], inside, outside])
	# Lightning's blast comes from its ray; it still belongs to the same shot.
	var storm = arena(8, 2)
	var rays: Array = []
	for angle in [30, 18]:
		storm.shot_shells(0, angle, 50, 0)
		rays.append(int(preload("res://scripts/lightning_combat.gd").blast_parameters(storm.actors[0]).percent))
	check(rays == [100, 80], "Lightning rays follow the zone, got %s" % [rays])
	# One flag per shot: Dual+ fires both weapons under the selected weapon's zone.
	var dual = arena(6, 2, ["dual_plus"])
	dual.actors[0].turn_item = "dual_plus"
	check(hit(dual, dual.shot_shells(0, 20, 50, 0)[1]) == int(113 * 0.8), "Dual+ keeps the selected shot's zone for the second weapon")

func test_zone_prediction() -> void:
	# Ice at 20 degrees is legal and outside 30-60. The CPU seat obeys it too.
	for shooter in 2:
		var model = Probe.fixture(11, 11)
		var other := 1 - shooter
		model.active = shooter
		model.actors[shooter].facing = 1 if shooter == 0 else -1
		model.phase = Match.PHASE_AIM
		model.stamp_tilt()
		var untouched: Array = model.actors.duplicate(true)
		var power := 0.0
		for candidate in range(20, 100):
			if int(model.predict_shot(shooter, 20.0, candidate, 0).actor) == other:
				power = candidate
				break
		check(model.actors == untouched, "A prediction leaves the live actors alone")
		check(power > 0.0 and model.fire(20.0, power, 0), "Seat %d reaches the target at 20 degrees" % shooter)
		var sim = Snapshot.capture(model)
		Snapshot.arm(sim, shooter, 0, sim.shot_shells(shooter, 20.0, power, 0))
		model.events.clear()
		for tick in 400:
			if model.phase != Match.PHASE_FLIGHT:
				break
			sim.advance_projectiles(0.05)
			model.advance_projectiles(0.05)
		var impacts: Array = model.events.filter(func(event): return event.type == "explosion")
		var dealt: Array = model.events.filter(func(event): return event.type == "damage" and event.actor == other)
		check(impacts.size() == 1 and dealt.size() == 1 and model.events == sim.events, "Seat %d: the real shot equals the prediction" % shooter)
		check(not bool(model.actors[shooter].get("true_aim", true)), "Seat %d shoots outside the zone" % shooter)
		if impacts.size() == 1 and dealt.size() == 1:
			var full: Dictionary = Impact.parameters(model.shot_shells(shooter, 45.0, power, 0)[0], model.actors[shooter])
			full.percent = int(native.percent[""][1])
			var expected := Shared.amount(untouched[other], Vector2i(impacts[0].position), full)
			check(int(dealt[0].amount) == expected, "Seat %d deals %d, got %d" % [shooter, expected, dealt[0].amount])

func test_item_percent() -> void:
	# Boomer S1 on the Bigfoot centre: 243 at 100%. Inside 45 degrees, outside 20.
	var plain = arena(6, 2)
	check(hit(plain, plain.shot_shells(0, 45, 50, 0)[0]) == 243, "Boomer T1 control at the Bigfoot centre")
	for item in ["power_up", "blood"]:
		for side in 2:
			var model = arena(6, 2, [item])
			model.use_item(0)
			var percent := int(native.percent[item][side])
			var shell: Dictionary = model.shot_shells(0, [45, 20][side], 50, 0)[0]
			var expected := int(int(254 * percent / 100.0) * 96 / 100.0)
			var got := hit(model, shell)
			check(got == expected, "%s at %d%%: %d, got %d" % [item, percent, expected, got])

func test_healing_items() -> void:
	for id in native.items:
		for item in native.items[id]:
			for slot in 2:
				var model = arena(int(id), 2, [item])
				var actor: Dictionary = model.actors[0]
				actor.hp = int(actor.max_hp) - [600, 10][slot]
				model.use_item(0)
				check(int(actor.hp) == int(native.items[id][item][slot]), "Mobile %s, %s from %d below the maximum: %d, got %d" % [id, item, [600, 10][slot], native.items[id][item][slot], actor.hp])
	var weak = arena(2, 2, ["blood"])
	weak.actors[0].hp = 50
	weak.use_item(0)
	check(int(weak.actors[0].hp) == 1, "Blood never takes the last point")
	for row in [["energy_up_1", "15%", "20%"], ["energy_up_2", "25%", "30%"], ["blood", "20%", "8%"], ["power_up", "20%", "20%"], ["bunge_shot", "25%", "25%"]]:
		var text: String = Items.definition(row[0]).description
		check(text.contains(row[1]) and text.contains(row[2]), "The %s description states the real numbers" % row[0])

func test_bunge() -> void:
	for row in native.bunge:
		var model = arena(int(row[0]), 2, ["bunge_shot"])
		if bool(row[2]):
			model.use_item(0)
		var amounts: Array = []
		for step in 8:
			# 35 degrees is inside the full-power zone of every mobile.
			amounts.append(hit(model, model.shot_shells(0, 35, 50, int(row[1]))[0], Vector2i(step * 10, 0)))
		var expected: Array = row[4].map(func(value): return int(value))
		check(amounts == expected, "Mobile %d weapon %d bunge %s: %s, got %s" % [row[0], row[1], row[2], expected, amounts])
	# The client gives no Bunge to mines and rays: damage reach stays, and the
	# wider crater there is the older declared adaptation.
	var mine: Dictionary = arena(7, 2).shot_shells(0, 35, 50, 1)[0]
	mine.raon_mine = true
	var widened = arena(7, 2, ["bunge_shot"])
	widened.use_item(0)
	Impact.prepare(mine, widened.actors[0])
	check(int(mine.impact_dimension) == 42 and int(mine.impact_crater_percent) == 125, "Raon mines keep their damage reach under Bunge")
	var ray: Dictionary = preload("res://scripts/lightning_combat.gd").blast_parameters(widened.actors[0])
	check(int(ray.dimension) == 40, "Lightning rays keep their damage reach under Bunge, got %d" % ray.dimension)
