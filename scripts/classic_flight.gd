extends RefCounted
## Extra flight of the classic mobiles, on the same projectile dictionary the
## prediction copies. Rules come from the OpenBound projectile classes where
## that mobile exists there, and from characterdata where it does not.
##
## open: Armor SS scales power and diameter at the end of its hold. Turtle SS starts
##   change at tick44; after10 EPA ticks it divides into6 and removes its parent.
## Trico T2/SS use their private native state in trico_flight.gd (ADR-163).
## Raon S1 and Turtle S2 keep their separate native integer wave schedules.
## mine: Raon S2/SS leaves a mine. It walks up to 90 px on its owner's turn and
##   explodes inside 90 px (ProjectileRaonLauncherS2MineSquaredProximityRange).
## bolt: Lightning electricity added at the impact.

const ShotImpact = preload("res://scripts/shot_impact.gd")
const Shared = preload("res://scripts/aduka_combat.gd")
const JewelCombat = preload("res://scripts/jewel_combat.gd")
const TricoFlight = preload("res://scripts/trico_flight.gd")
const IceEffects = preload("res://scripts/ice_effects.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Combat = preload("res://scripts/combat.gd")
const Damage = preload("res://scripts/damage.gd")
const ShellState = preload("res://scripts/shell_state.gd")
const GoldTracker = preload("res://scripts/gold_tracker.gd")
const MageFlight = preload("res://scripts/mage_flight.gd")
const TurtleFlight = preload("res://scripts/turtle_flight.gd")
const RaonEffect = preload("res://scripts/raon_effect.gd")
const AsateEffect = preload("res://scripts/asate_effect.gd")
const AdukaEffect = preload("res://scripts/aduka_effect.gd")
const Physics = preload("res://scripts/classic_ballistics.gd")
const MINE_RANGE := 90.0
const MINE_STEPS := 90
# Dragon (ADR-154). S1/S2 are PrimaryShot_Bullet14 (sparks only, no body); the
# SS Explode 0x46ca60 calls the spawner 0x4388e0 five times.
const DRAGON_SPARKS := "dragon_sparks"
const DRAGON_SS := "dragon_ss"
const DRAGON_CHILD := "dragon_child"
const DRAGON_CHILDREN := 5
# 0x4388e0 velocity: (cos, -sin) of the inward heading times 2560 (0x55808c /
# 0x558088), acceleration cells 0xaf4/0xd18 written 0: no gravity, no wind.
const DRAGON_CHILD_SPEED := 2560.0

static func prepare(projectile: Dictionary, entry: Dictionary) -> void:
	AdukaEffect.prepare(projectile)
	if RaonEffect.active(projectile):
		RaonEffect.prepare(projectile,entry)
	if MageFlight.active(projectile):
		MageFlight.prepare(projectile,int(round(float(projectile.phase)*180.0/PI)))
	projectile.orbit = entry.get("orbit", Vector2.ZERO)
	projectile.spin = float(entry.get("spin", 0.0))
	projectile.phase_orbit = float(entry.get("phase", 0.0))
	if str(projectile.get("flight","")) == TurtleFlight.MODE:
		TurtleFlight.prepare(projectile,int(entry.get("wave_phase",0)))

static func hit_point(projectile: Dictionary, carrier: Vector2) -> Vector2:
	if TricoFlight.active(projectile):
		return TricoFlight.hit_point(projectile,carrier)
	if RaonEffect.active(projectile):
		return RaonEffect.hit_point(projectile,carrier)
	if MageFlight.active(projectile):
		return MageFlight.hit_point(projectile,carrier)
	if str(projectile.get("flight","")) == TurtleFlight.MODE:
		return TurtleFlight.hit_point(projectile,carrier)
	var orbit: Vector2 = projectile.get("orbit", Vector2.ZERO)
	if orbit == Vector2.ZERO:
		return carrier
	return carrier + orbit.rotated(float(projectile.phase_orbit) + float(projectile.age) * float(projectile.spin))

static func finish_tick(projectile: Dictionary) -> void:
	TricoFlight.finish_tick(projectile)
	AsateEffect.finish_child_tick(projectile)
	RaonEffect.finish_tick(projectile)
	if MageFlight.active(projectile):
		MageFlight.finish_tick(projectile)
	if str(projectile.get("flight","")) == TurtleFlight.MODE:
		TurtleFlight.finish_tick(projectile)

static func hold(projectile: Dictionary, travel: float) -> bool:
	var remaining := float(projectile.get("hold", 0.0))
	if remaining <= 0.0000001:
		return false
	# The frozen model has no new movement endpoints. Reusing the arrival
	# segment would make the renderer replay that segment once every20Hz tick.
	projectile.previous_draw_pos = projectile.pos
	projectile.previous_hit_pos = projectile.hit_pos
	projectile.hold = 0.0 if remaining-travel <= 0.0000001 else remaining-travel
	# Armor resumes in cnormal; Turtle's EPA finishes the parent and the common
	# simulation replaces it with its children. Never fly a terminal change frame.
	if str(projectile.get("flight", "")) == "open" and bool(projectile.get("opened", false)) and not bool(projectile.get("boomer", false)):
		if float(projectile.hold) <= 0.0:
			# 44da30: only the resumed Armor shell has transformed power.
			if int(projectile.get("vehicle",0)) == 4 and projectile.has("impact_dimension"):
				projectile.damage = Physics.quot(int(projectile.damage)*200,100)
				projectile.impact_dimension = Physics.quot(int(projectile.impact_dimension)*120,100)
				projectile.blast_radius = float(projectile.impact_dimension)*0.5
			projectile.ss_state = "split" if int(projectile.get("burst",0)) > 0 else "cnormal"
			projectile.ss_state_tick = 0
		else:
			projectile.ss_state_tick = int(projectile.get("ss_state_tick", 0)) + 1
	projectile.age += travel
	return true

static func open_shell(projectile: Dictionary) -> void:
	if str(projectile.get("flight", "")) != "open":
		return
	if bool(projectile.get("opened", false)):
		if not bool(projectile.get("boomer", false)) and str(projectile.get("ss_state", "normal")) == "cnormal":
			projectile.ss_state_tick = int(projectile.get("ss_state_tick", 0)) + 1
		return
	var transform_ticks := int(projectile.get("transform_ticks",0))
	if transform_ticks > 0:
		if int(projectile.get("flight_ticks",0)) < transform_ticks:
			return
	elif float(projectile.age) < float(projectile.get("transform_at", 0.0)):
		return
	projectile.opened = true
	if not bool(projectile.get("boomer", false)):
		projectile.ss_state = "change"
		projectile.ss_state_tick = 0
	projectile.hold = float(projectile.get("transform_hold",0.73))

static func split_open_shell(model, projectile: Dictionary) -> bool:
	if str(projectile.get("ss_state","")) != "split":
		return false
	# Division is a stage transition, not an impact: no terrain carving,
	# blast damage, Gold attribution or extra explosion sound in the air.
	burst(model,projectile,projectile.hit_pos,projectile.velocity)
	return true

static func begin_chain(projectile: Dictionary, position: Vector2, facing: float) -> bool:
	if str(projectile.get("flight", "")) != "chain" or bool(projectile.get("chaining", false)):
		return false
	projectile.chaining = true
	projectile.chain_left = int(projectile.get("chain", 8)) - 1
	projectile.chain_wait = float(projectile.get("chain_gap", 0.1))
	projectile.chain_origin = position
	projectile.chain_angle = Vector2(projectile.velocity).angle()
	projectile.chain_sign = facing
	projectile.chain_index = 1
	return true

static func chain_point(projectile: Dictionary) -> Vector2:
	var index := int(projectile.chain_index)
	var turn := 1.0 if index % 2 == 0 else -1.0
	var angle := float(projectile.chain_angle) + index * turn * deg_to_rad(45.0) * float(projectile.chain_sign)
	return Vector2(projectile.chain_origin) + Vector2(float(projectile.get("chain_step", 20.0)), 0).rotated(angle)

static func tick_chain(projectile: Dictionary, travel: float) -> bool:
	if not bool(projectile.get("chaining", false)):
		return false
	projectile.chain_wait = float(projectile.chain_wait) - travel
	projectile.age += travel
	if float(projectile.chain_wait) > 0.0:
		return true
	return int(projectile.chain_left) > 0

static func advance_chain(projectile: Dictionary) -> Vector2:
	projectile.chain_left = int(projectile.chain_left) - 1
	projectile.chain_wait = float(projectile.get("chain_gap", 0.1))
	var point := chain_point(projectile)
	projectile.chain_index = int(projectile.chain_index) + 1
	projectile.hit_pos = point
	return point

static func plant_mine(model, projectile: Dictionary, position: Vector2) -> void:
	if str(projectile.get("flight", "")) != "mine":
		return
	var owner := int(projectile.get("owner",model.shot_actor))
	var mine := RaonEffect.create_mine(projectile,position,owner,int(projectile.get("vehicle",model.actors[owner].vehicle)),float(model.actors[owner].facing))
	ShotImpact.prepare(mine,model.actors[owner])
	model.mines.append(mine)
	model.events.append({"type":"mine_plant","position":position,"actor":owner,"weapon":int(projectile.weapon),"vehicle":int(projectile.get("vehicle",7))})

static func _nearest_actor(model, mine: Dictionary) -> int:
	var closest := -1
	var best := INF
	for index in range(model.actors.size()):
		if int(model.actors[index].hp) <= 0:
			continue
		var gap := Vector2(model.actors[index].pos).distance_squared_to(Vector2(mine.pos))
		if gap < best:
			best = gap
			closest = index
	return closest

static func _mine_hits(model, mine: Dictionary) -> int:
	var center := Vector2(mine.pos) + Vector2(0, 5)
	for index in range(model.actors.size()):
		if int(model.actors[index].hp) <= 0:
			continue
		if Combat.box_gap(center, model.actors[index]) <= 0.0:
			return index
	return -1

static func _detonate_mine(model, index: int) -> void:
	var mine: Dictionary = model.mines[index]
	model.mines.remove_at(index)
	var dead: Array = model.actors.map(func(actor): return int(actor.hp) <= 0)
	var event_start: int = model.events.size()
	var center: Vector2 = RaonEffect.blast_point(mine) if bool(mine.get("raon_mine",false)) else Vector2(mine.pos)
	var removed: int
	if bool(mine.get("raon_mine",false)):
		var data := ShotImpact.parameters(mine,model.actors[int(mine.owner)])
		var dimension := Physics.quot(int(data.dimension)*int(mine.impact_crater_percent),100)
		mine.radius = float(data.dimension)*0.5
		removed = model.terrain.carve_native(Shared.crater_spans(Vector2i(center),dimension,int(data.aspect)))
		JewelCombat.native_blast(model,Vector2i(center),data,int(mine.owner))
		Shared.apply(model.actors,model.events,Vector2i(center),data)
	else:
		model.blast(center, float(mine.radius), float(mine.damage), 0.0, 0.0, int(mine.owner), IceEffects.attack_mask(int(mine.vehicle),int(mine.weapon)))
		removed = model.terrain.carve(center,float(mine.radius))
	GoldTracker.collect_mine(model, event_start, int(mine.owner), dead)
	model.events.append({"type": "explosion", "actor": int(mine.owner), "position": center, "radius": mine.radius, "weapon": mine.weapon, "vehicle": mine.vehicle, "raon_mine":true, "collided_actor": -1, "removed": removed, "angle": 0.0})

static func walk_mines(model) -> void:
	var owner: int = int(model.active)
	RaonEffect.begin_turn(model.mines,model.actors,owner)
	for mine in model.mines:
		if bool(mine.get("raon_mine",false)):
			continue
		if int(mine.owner) != owner or bool(mine.get("crystal", false)) or bool(mine.get("crawl", false)):
			continue
		var target := _nearest_actor(model, mine)
		if target < 0:
			continue
		var goal_x := float(model.actors[target].pos.x)
		for _step in MINE_STEPS:
			var dx := goal_x - float(mine.pos.x)
			if absf(dx) < 1.0:
				break
			var next_x := float(mine.pos.x) + signf(dx)
			var ground := float(model.terrain.surface_at(next_x, float(mine.pos.y) - 40.0))
			if model.terrain.is_void(ground):
				break
			mine.pos = Vector2(next_x, ground - 5.0)
			if _mine_hits(model, mine) >= 0:
				break

## Raon SS mine: keep walking the way it faces, flip at a gap, burst on a
## mobile or when the 360-step budget ends.
static func crawl_mines(model, delta: float) -> void:
	for index in RaonEffect.step_mines(model.mines,model.actors,model.terrain,delta,model.jewel_state.entities if model.mode=="jewel" else []):
		_detonate_mine(model,index)
	# AnimateMine bounds: a mine that left the world disappears without a blast.
	for index in range(model.mines.size()-1,-1,-1):
		if bool(model.mines[index].get("lost",false)):
			model.mines.remove_at(index)
	var spent: Array[int] = []
	for index in range(model.mines.size()):
		var mine: Dictionary = model.mines[index]
		if bool(mine.get("raon_mine",false)):
			continue
		if not bool(mine.get("crawl", false)) or int(mine.get("steps", 0)) <= 0:
			continue
		mine.debt = float(mine.get("debt", 0.0)) + delta * 60.0
		while float(mine.debt) >= 1.0 and int(mine.steps) > 0:
			mine.debt = float(mine.debt) - 1.0
			mine.steps = int(mine.steps) - 1
			var next_x := float(mine.pos.x) + float(mine.dir)
			var ground: float = model.terrain.surface_at(next_x, float(mine.pos.y) - 40.0)
			if model.terrain.is_void(ground):
				mine.dir = -float(mine.dir)
				continue
			mine.pos = Vector2(next_x, ground - 5.0)
			if _mine_hits(model, mine) >= 0:
				mine.steps = 0
				break
		if int(mine.steps) <= 0:
			spent.append(index)
	spent.reverse()
	for index in spent:
		if index < model.mines.size():
			_detonate_mine(model, index)

static func detonate_mines(model) -> void:
	for index in range(model.mines.size() - 1, -1, -1):
		if _mine_hits(model, model.mines[index]) >= 0:
			_detonate_mine(model, index)

## LightningUpdateBehavior: step 3 px along -angle from the impact. The blast
## stays on the last ground or mobile touched. Mobiles the beam passes after
## that point take the extra shock.
static func _trace_beam(model, origin: Vector2, angle: float, extra_radius: float) -> Dictionary:
	var cursor := origin
	var blast_at := origin
	var shocked := {}
	var world: Vector2 = model.terrain.world_size()
	var offset := Vector2(3, 0).rotated(-angle)
	for _guard in 2000:
		if cursor.x < 0.0 or cursor.y < 0.0 or cursor.x >= world.x or cursor.y >= world.y:
			break
		for index in range(model.actors.size()):
			if not bool(model.actors[index].get("out", false)) and Combat.box_gap(cursor, model.actors[index]) < extra_radius:
				shocked[index] = true
		var hit_actor := false
		for index in range(model.actors.size()):
			if int(model.actors[index].hp) > 0 and Combat.box_gap(cursor, model.actors[index]) <= 0.0:
				hit_actor = true
		if model.terrain.is_solid(cursor) or hit_actor:
			shocked.clear()
			blast_at = cursor
		cursor += offset
	var indexes: Array = shocked.keys()
	return {"at": blast_at, "shocked": indexes}

static func _shock(model, indexes: Array, amount: float) -> void:
	for index in indexes:
		Damage.deal_damage(model.actors, model.events, int(index), int(amount))

static func bolts(model, projectile: Dictionary, position: Vector2) -> void:
	var damage := float(projectile.get("bolt", 0.0))
	if damage <= 0.0:
		return
	var radius := float(projectile.get("bolt_radius", 25.0))
	var extra := float(projectile.get("bolt_extra", 0.0))
	var extra_radius := float(projectile.get("bolt_extra_radius", radius))
	var count := int(projectile.get("bolt_count", 1))
	var angles: Array = projectile.get("bolt_angles", [PI * 0.5])
	if count < 0:
		var reach := float(projectile.get("bolt_reach", 100.0))
		for actor in model.actors:
			if bool(actor.get("out", false)) or Vector2(actor.pos).distance_to(position) > reach:
				continue
			var traced: Dictionary = _trace_beam(model, Vector2(actor.pos), PI * 0.5, extra_radius)
			if Vector2(traced.at).distance_to(Vector2(actor.pos)) > 4.0:
				model.blast(Vector2(traced.at), radius, damage, 0.0, 0.0, model.shot_actor)
			_shock(model, traced.shocked, extra)
		return
	for angle in angles:
		var traced: Dictionary = _trace_beam(model, position, float(angle), extra_radius)
		if Vector2(traced.at).distance_to(position) > 4.0:
			model.blast(Vector2(traced.at), radius, damage, 0.0, 0.0, model.shot_actor)
		_shock(model, traced.shocked, extra)

static func burst(model, projectile: Dictionary, position: Vector2, velocity: Vector2) -> void:
	var flight := str(projectile.get("flight", ""))
	if flight == DRAGON_SS:
		for shell in dragon_children(projectile, Vector2i(position.floor()), model.weapon_rules(int(projectile.get("owner", model.shot_actor)), 2)):
			ShotImpact.prepare(shell,model.actors[int(shell.owner)])
			model.projectiles.append(shell)
		return
	# Dragon SS (ExplodeSuperShot_Bullet14) spawns five child shots at the
	# impact. Turtle SS only bursts after the shell has opened.
	if flight == "open" and str(projectile.get("ss_state","")) != "split":
		return
	if flight != "open" and flight != "split":
		return
	var count := int(projectile.get("burst", 0))
	if count <= 0:
		return
	var motion: Vector2i = projectile.fp_velocity if projectile.fp_ready else Physics.velocity_fp(velocity)
	var acceleration: Vector2i = projectile.fp_acceleration * 2
	var rules := {"damage": int(projectile.damage), "radius": float(projectile.blast_radius)}
	for fragment in TurtleFlight.fragment_velocities(motion, count):
		var shell := ShellState.create(position, Vector2(fragment) / (256.0 * Combat.STEP), 0.0, rules, int(projectile.weapon), 0)
		# 432d30/432de1 double the parent's frozen acceleration, including wind.
		Physics.seed(shell, Physics.position_fp(position), fragment, acceleration)
		prepare(shell, {})
		shell.child = true
		shell.launched = true
		shell.owner = int(projectile.get("owner",model.shot_actor))
		shell.vehicle = int(projectile.get("vehicle",model.actors[shell.owner].vehicle))
		shell.volley = int(projectile.get("volley",0))
		ShotImpact.prepare(shell,model.actors[shell.owner])
		model.projectiles.append(shell)

## 0x46ca60 -> 0x4388e0(i, x, y, theta, radius, 5, parent). theta starts at
## (45 - step) * 2 and grows by step (cells 0x33c8 / 0x35ec of the SS: the
## type-13 extras 30 / 200), so the children wait on the upper half circle at
## 30..150 degrees and fly in toward the impact (theta + 180).
static func dragon_children(projectile: Dictionary, impact: Vector2i, rules: Dictionary) -> Array:
	var step := int(rules.get("dragon_step", 30))
	var radius := int(rules.get("dragon_radius", 200))
	var theta := (45 - step) * 2
	var children: Array = []
	for index in DRAGON_CHILDREN:
		var start := impact + Vector2i(int(Physics.s(theta + 90) * float(radius)), int(-(Physics.s(theta) * float(radius))))
		var heading := theta + 180
		var velocity := Vector2i(int(Physics.s(heading + 90) * DRAGON_CHILD_SPEED), int(Physics.s(heading) * -DRAGON_CHILD_SPEED))
		var child_rules: Dictionary = rules.duplicate(true)
		child_rules.flight = DRAGON_CHILD
		var shell := ShellState.create(Vector2(start), Vector2(velocity) / (256.0 * Combat.STEP), 0.0, child_rules, 2, index)
		Physics.seed(shell, start * 256, velocity, Vector2i.ZERO)
		shell.launch_velocity_fp = velocity
		shell.child = true
		shell.launched = true
		shell.owner = int(projectile.get("owner", 0))
		shell.vehicle = int(projectile.get("vehicle", 14))
		shell.volley = int(projectile.get("volley", 0))
		# Electricity/Thor stay with the shell that met them, once (as ASate's
		# guide): five children must not multiply the shock or the beam.
		shell.electric = false
		shell.thor = false
		shell.dragon_index = index
		children.append(shell)
		theta += step
	return children
