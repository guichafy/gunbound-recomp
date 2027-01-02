extends "res://tests/support/suite.gd"
const Match = preload("res://scripts/match.gd")
const Mobiles = preload("res://scripts/mobiles.gd")
const Terrain = preload("res://scripts/terrain.gd")
const Aduka = preload("res://scripts/aduka_effect.gd")

func run() -> void:
	var emission := Mobiles.emission(16,1)
	check(emission.size() == 3,"Requested T2 has three independent creatures")
	var script = load("res://scripts/aduka_combat.gd")
	check(script != null,"Native Aduka damage and collision resolver exists")
	if script == null:
		finish("ADUKA COMBAT CHECKS")
		return
	var fixtures: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/aduka_damage_native.json"))
	for row in fixtures:
		check(script.falloff(Vector2i(row[0],row[1]),int(row[2]),int(row[3])) == int(row[4]),"PE45db20 independent falloff fixture%s"%str(row))
	var actor := {"vehicle":16,"pos":Vector2(100,100),"hp":1000,"shield":0,"facing":1,"tilt":0.0,"attributes":[0,0,0,0,0,0,0,0]}
	check(script.origin(actor) == Vector2i(100,120),"Native hotspot conversion matches existing hull registration")
	check(script.hit_actor(Vector2i(86,96),actor) and script.hit_actor(Vector2i(114,120),actor),"AABB includes exact corners")
	check(not script.hit_actor(Vector2i(85,96),actor) and not script.hit_actor(Vector2i(114,121),actor),"AABB rejects first pixels outside")
	check(script.center(actor) == Vector2i(100,108),"Damage uses center rather than ground/box distance")
	# 45f300 and 45f5d0 with DAT-initialized actors, including both flag branches.
	var offsets: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/turtle_ss_native.json")).offsets
	for name in offsets:
		var target := actor.duplicate(true)
		target.vehicle = 1 if name == "mage" else 16
		for row in offsets[name]:
			target.tilt = deg_to_rad(-row[0])
			check(script.tilt_offset(target) == Vector2i(row[1], row[2]), "PE tilt %s %s" % [name, row])
	var bunge = Match.new()
	bunge.start(16,1,42,"", "original",null,["bunge_shot"])
	var normal_shell: Dictionary = bunge.shot_shells(0,35,60,0)[0]
	bunge.use_item(0)
	var dig_shell: Dictionary = bunge.shot_shells(0,35,60,0)[0]
	check(int(dig_shell.aduka_dimension)==int(normal_shell.aduka_dimension)*5/4,"Bunge widens crater and damage by a quarter")
	var base: Dictionary = script.t1_parameters(normal_shell,bunge.actors[0])
	check(script.amount(actor,Vector2i(100,108),base) == 144,"T1 center 152 × (91+4) / 100 truncates to 144")
	check(script.amount(actor,Vector2i(100,150),base) == 0,"Strict42px boundary has zero damage")
	actor.attributes[2] = 50
	check(script.amount(actor,Vector2i(100,108),base) == 83,"Defense50 subtracts 40 before element +4, 152 × 55 / 100")
	actor.attributes[2] = 0
	var beam := {"power":100,"dimension":44,"aspect":150,"flags":4,"percent":100}
	check(script.amount(actor,Vector2i(100,108),beam) == 91,"Thor center is91; guide has no own blast")
	var damage_events: Array = []
	actor.hp = 5
	actor.shield = 10
	check(script.apply([actor],damage_events,Vector2i(100,108),beam,true) == 91,"XP counts computed91 even if only15 health/shield remain")
	check(actor.hp == 0 and actor.shield == 0,"Model publishes terminal HP0 after native remainder")
	var terrain := Terrain.new()
	terrain.WIDTH = 80
	terrain.HEIGHT = 80
	terrain.cells.resize(6400)
	terrain.cells.fill(0)
	terrain.enable_native()
	terrain.native_cells[40*160+41] = 1
	var contact: Dictionary = script.projectile_contact(Vector2i(0,40),Vector2i(80,40),terrain,[])
	check(contact.get("position",Vector2.INF) == Vector2(41,40),"ADR-191 1px guard catches an isolated pixel that stride8 skipped")
	terrain.native_cells[40*160+48] = 1
	contact = script.projectile_contact(Vector2i(0,40),Vector2i(80,40),terrain,[])
	check(contact.get("position",Vector2.INF) == Vector2(41,40),"Coarse contact refines previous8px to the first solid pixel")
	var ray: Dictionary = script.thor_contact(Vector2i(0,40),Vector2i(20,40),terrain,[])
	check(ray.get("position",Vector2.INF) == Vector2(48,40),"Thor step2 continues beyond target and skips odd isolated pixel")
	var copy = terrain.collision_copy()
	copy.native_cells[40*160+41] = 0
	check(terrain.native_solid(Vector2i(41,40)),"Prediction native pixel mask is isolated")
	test_strict_terrain_guard(script)
	test_barrel_guard()
	for weapon in 3:
		for facing in [-1,1]:
			var model = Match.new()
			model.start(16,1,93,"", "original",null,[],[],[],0,16)
			model.actors[0].facing = facing
			model.actors[0].ss_lock = 0
			var shells: Array = model.shot_shells(0,35,60,weapon)
			check(shells.size() == [1,3,3][weapon],"Shared factory counts weapon%d facing%d"%[weapon,facing])
			var sim = load("res://scripts/flight_snapshot.gd").capture(model)
			var expected: Array = shells.duplicate(true)
			load("res://scripts/flight_snapshot.gd").arm(sim,0,weapon,expected)
			model.fire(35,60,weapon)
			for tick in 250:
				if model.phase != Match.PHASE_FLIGHT: break
				model.advance_projectile_tick(0.05)
			for tick in 250:
				if sim.phase != Match.PHASE_FLIGHT: break
				sim.advance_projectile_tick(0.05)
			var same: bool = model.weather.thor == sim.weather.thor
			for index in 2:
				for key in ["pos","hp","shield","tilt"]:
					same = same and model.actors[index][key] == sim.actors[index][key]
			check(same,"Native damage/contact execution equals prediction weapon%d facing%d"%[weapon,facing])
			check(model.terrain.native_cells == sim.terrain.native_cells,"Native craters execution equals prediction weapon%d facing%d"%[weapon,facing])
	finish("ADUKA COMBAT CHECKS")

func test_strict_terrain_guard(script) -> void:
	var wall := Terrain.new()
	wall.WIDTH = 80
	wall.HEIGHT = 80
	wall.cells.resize(6400)
	wall.cells.fill(0)
	wall.enable_native()
	# Rising diagonal where PE 0x455cc0 pre-increment shifts minor up by 3-4 px.
	wall.native_cells[36 * 160 + 30] = 1
	var diag: Dictionary = script.projectile_contact(Vector2i(20, 40), Vector2i(60, 24), wall, [])
	check(diag.get("position", Vector2.INF) == Vector2(30, 36) and int(diag.get("actor", 0)) == -1, "ADR-191 1px guard catches rising diagonal skipped by pre-increment")
	# Thin wall in front of an actor must block the shot instead of hitting through terrain.
	var behind := {"vehicle": 16, "pos": Vector2(55, 24), "hp": 1000, "shield": 0, "facing": 1, "tilt": 0.0, "attributes": [0, 0, 0, 0, 0, 0, 0, 0]}
	var blocked: Dictionary = script.projectile_contact(Vector2i(20, 40), Vector2i(60, 24), wall, [behind])
	check(blocked.get("position", Vector2.INF) == Vector2(30, 36) and int(blocked.get("actor", 0)) == -1, "ADR-191 thin terrain in front of an actor blocks the hit")
	wall.native_cells[36 * 160 + 30] = 0
	var direct: Dictionary = script.projectile_contact(Vector2i(20, 40), Vector2i(60, 24), wall, [behind])
	check(int(direct.get("actor", -1)) == 0, "Removing the thin wall restores direct actor contact")
	# Thin wall in an earlier stride window must stop before a second wall farther along.
	wall.native_cells[40 * 160 + 12] = 1
	for x in range(34, 39):
		wall.native_cells[40 * 160 + x] = 1
	var first_wall: Dictionary = script.projectile_contact(Vector2i(10, 40), Vector2i(60, 40), wall, [])
	check(first_wall.get("position", Vector2.INF) == Vector2(12, 40), "ADR-191 thin wall in an earlier stride window stops before a farther wall")
	# Solid starting pixel cannot be escaped by pre-incrementing past distance 0.
	wall.native_cells.fill(0)
	wall.native_cells[40 * 160 + 10] = 1
	var solid_start: Dictionary = script.projectile_contact(Vector2i(10, 40), Vector2i(60, 40), wall, [])
	check(solid_start.get("position", Vector2.INF) == Vector2(10, 40), "ADR-191 solid start pixel registers immediately")

func wall_match(vehicle: int, item: String = ""):
	var model = Match.new()
	model.start(vehicle, 1, 7, "", "original", null, [] if item.is_empty() else [item])
	model.weather.columns.clear()
	model.weather.thor.active = false
	model.weather.queue = [{"type": "wind", "extra": 0}]
	model.wind = Vector2.ZERO
	model.terrain.WIDTH = 400
	model.terrain.HEIGHT = 200
	model.terrain.cells.resize(400 * 200)
	model.terrain.cells.fill(0)
	model.terrain.image = null
	model.terrain.texture = null
	model.terrain.visual = null
	model.terrain.visual_texture = null
	for y in range(100, 200):
		for x in 400:
			model.terrain.cells[y * 400 + x] = 1
	# Thin 4px wall at world x=142..145, y=100..199 between cannon_pivot (x=120) and muzzle (~153).
	for y in range(50, 100):
		for x in range(71, 73):
			model.terrain.cells[y * 400 + x] = 1
	model.terrain.first_solid_y = model.terrain.find_first_solid_y()
	model.terrain.native_cells = PackedByteArray()
	model.terrain.enable_native()
	model.actors[0].pos = Vector2(120.0, 200.0 - model.stance_of(0))
	model.actors[0].facing = 1
	model.actors[0].ss_lock = 0
	model.actors[1].pos = Vector2(500.0, 200.0 - model.stance_of(1))
	model.stamp_tilt()
	if not item.is_empty():
		model.use_item(0)
	model.events.clear()
	return model

func test_barrel_guard() -> void:
	# Both native-mask (Mage) and raycast-mask (Ice) shots stop on a wall between pivot and muzzle.
	for vehicle in [1, 11]:
		var model = wall_match(vehicle)
		var predicted: Dictionary = model.predict_shot(0, 30.0, 60.0, 0)
		check(model.fire(30.0, 60.0, 0), "Barrel guard fixture fires for vehicle %d" % vehicle)
		var impact := Vector2.INF
		for _step in 60:
			model.advance_projectiles(0.05)
			for event in model.events:
				if event.type == "explosion":
					impact = Vector2(event.position)
					break
			model.events.clear()
			if impact != Vector2.INF or model.phase != Match.PHASE_FLIGHT:
				break
		check(impact.x >= 141.0 and impact.x <= 146.0, "ADR-191 vehicle %d collides with wall inside 38px muzzle (%s)" % [vehicle, str(impact)])
		check(bool(predicted.get("hit", false)) and Vector2(predicted.position).is_equal_approx(impact), "ADR-191 prediction matches live barrel wall hit for vehicle %d" % vehicle)
	# Grub T2 ricochets off the wall instead of spawning past it.
	var grub = wall_match(13)
	check(grub.fire(30.0, 60.0, 1), "Grub T2 fires into barrel wall")
	var bounced := false
	for _step in 20:
		grub.advance_projectiles(0.05)
		for event in grub.events:
			if event.type == "ricochet" and float(event.position.x) <= 146.0:
				bounced = true
		grub.events.clear()
		if bounced:
			break
	check(bounced, "ADR-191 Grub T2 ricochets off wall between pivot and muzzle")
	# Nak T2 burrows into the wall; Nak SS (ghost) still passes through it.
	var nak_t2 = wall_match(3)
	check(nak_t2.fire(30.0, 60.0, 1), "Nak T2 fires into barrel wall")
	var burrowed := false
	for _step in 20:
		nak_t2.advance_projectiles(0.05)
		for event in nak_t2.events:
			if event.type == "burrow" and float(event.position.x) >= 141.0 and float(event.position.x) <= 146.0:
				burrowed = true
		nak_t2.events.clear()
		if burrowed:
			break
	check(burrowed, "ADR-191 Nak T2 burrows into wall inside 38px muzzle")
	var nak_ss = wall_match(3)
	check(nak_ss.fire(30.0, 60.0, 2), "Nak SS fires through barrel wall")
	var ss_exploded := false
	for _step in 6:
		nak_ss.advance_projectiles(0.05)
		if nak_ss.events.any(func(e): return e.type == "explosion"):
			ss_exploded = true
		nak_ss.events.clear()
	check(not ss_exploded and not nak_ss.projectiles.is_empty() and float(nak_ss.projectiles[0].pos.x) > 152.0, "ADR-191 Nak SS ghost still passes through walls")
	# Teleport beacon lands on the shooter's side of the wall instead of crossing it.
	var tp = wall_match(1, "teleport")
	check(tp.fire(30.0, 60.0, 0), "Teleport beacon fires into barrel wall")
	var teleported := false
	for _step in 60:
		tp.advance_projectiles(0.05)
		if tp.events.any(func(e): return e.type == "teleport"):
			teleported = true
		tp.events.clear()
		if tp.phase != Match.PHASE_FLIGHT:
			break
	check(teleported and float(tp.actors[0].pos.x) < 142.0, "ADR-191 Teleport beacon stays on shooter side of wall")
