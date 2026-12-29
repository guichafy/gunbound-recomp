extends RefCounted
## Training 1×1 spawn policy (one side each) and team seats (native slots); native family resources and auxiliary jglim ranges.
const Maps = preload("res://scripts/maps.gd")
const Terrain = preload("res://scripts/terrain.gd")
# Search on each side of a native slot without ground of its own.
const SLOT_REACH := 80
static var candidates: Dictionary = {}

static func resolve(id: String, rng: RandomNumberGenerator, count: int = 2) -> Dictionary:
	if id=="random":
		var ids := Maps.available_ids()
		if ids.is_empty():return {}
		id = ids[rng.randi_range(0,ids.size()-1)]
	if not Maps.is_available(id):return {}
	var terrain = Terrain.new()
	if not terrain.load_map(id,false):return {}
	var map := Maps.get_map(id)
	var points: Array = []
	if count > 2:
		points = roll_seats(rng, map, terrain, count)
		if points.is_empty():
			return {}
	elif id==Maps.DEFAULT:
		points = roll_miramo_spawns(rng, map, terrain.world_size().x)
		if points.is_empty():
			return {}
	else:
		if not candidates.has(id):
			var sides := [[],[]]
			for slot in map.spawn_ranges:
				var groups := [[],[]]
				for x in range(maxi(0,int(slot.x_min)),mini(int(terrain.world_size().x)-1,int(slot.x_max))+1):
					var ground := slot_ground(terrain, slot, x)
					if not terrain.is_void(ground):
						groups[0 if x<terrain.world_size().x/2 else 1].append(Vector2(x,ground))
				for side in 2:
					if not groups[side].is_empty():sides[side].append(groups[side])
			candidates[id] = sides
		for groups in candidates[id]:
			if groups.is_empty():return {}
			var group: Array = groups[rng.randi_range(0,groups.size()-1)]
			points.append(group[rng.randi_range(0,group.size()-1)])
	return {"map_id":id,"world_width":int(terrain.world_size().x),"spawns":points}

static func slot_ground(terrain, slot: Dictionary, x: int) -> float:
	var from_y := 0.0 if slot.y==null else float(slot.y)
	var ground: float = terrain.surface_at(float(x),from_y)
	# A range Y may lie inside land. Rise only within this solid run;
	# crossing air would select a different (upper) platform.
	while ground>=Terrain.SCALE and terrain.is_solid(Vector2(x,ground-Terrain.SCALE)):
		ground-=Terrain.SCALE
	return ground

## One native slot per seat, dealt at random, so the teams mix along the map.
static func roll_seats(rng: RandomNumberGenerator, map: Dictionary, terrain, count: int) -> Array:
	var slots: Array = map.spawn_ranges.duplicate()
	for index in range(slots.size() - 1, 0, -1):
		var swap := rng.randi_range(0, index)
		var held = slots[index]
		slots[index] = slots[swap]
		slots[swap] = held
	var points: Array = []
	for slot in slots:
		var options: Array = []
		# Three B sides list a single column just off the land: widen until it lands.
		for reach in range(0, SLOT_REACH + 1, 8):
			for x in range(maxi(0,int(slot.x_min)-reach),mini(int(terrain.world_size().x)-1,int(slot.x_max)+reach)+1):
				var ground := slot_ground(terrain, slot, x)
				if not terrain.is_void(ground):
					options.append(Vector2(x, ground))
			if not options.is_empty():
				break
		if not options.is_empty():
			points.append(options[rng.randi_range(0, options.size() - 1)])
		if points.size() == count:
			return points
	return []

## Shared by room selection and direct Match.start. The two draws are part of
## the seeded training contract, including the original source Y on each side.
static func roll_miramo_spawns(rng: RandomNumberGenerator, map: Dictionary, world_width: float) -> Array:
	var points := []
	for left in [true, false]:
		var options := Maps.spawn_points(map, left, world_width)
		if options.is_empty():
			return []
		points.append(options[rng.randi_range(0, options.size() - 1)])
	return points
