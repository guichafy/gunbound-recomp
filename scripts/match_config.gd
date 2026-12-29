extends RefCounted
## Pure inputs for a match of 2 to 8 pilots in two teams. No scene, profile or live RNG survives
## resolution. A fresh session can reuse the result, including a Random map.
const Maps = preload("res://scripts/maps.gd")
const MapChoice = preload("res://scripts/map_choice.gd")
const MatchMode = preload("res://scripts/match_mode.gd")
const Mobiles = preload("res://scripts/mobiles.gd")
const Items = preload("res://scripts/items.gd")
const Attributes = preload("res://scripts/player_attributes.gd")

const LOCAL := "local"
const CPU := "cpu"
const RANDOM_OPENING := -1
const TEAM_LIMIT := 4

static func participant(vehicle: int, controller: String, pilot: Dictionary = {}) -> Dictionary:
	var values := Attributes.sanitize(pilot.get("attributes", []))
	var result := {
		"vehicle": Mobiles.normalize(vehicle), "controller": controller,
		"name": str(pilot.get("name", "")),
		"items": Items.sanitize(pilot.get("items", [])),
		"equipment": pilot.get("equipment", {}).duplicate(true),
		"attributes": Attributes.with_equipment(values, pilot.get("bonuses", [])),
	}
	result.items.make_read_only()
	result.attributes.make_read_only()
	result.equipment.make_read_only()
	result.make_read_only()
	return result

## Room starts supply the resolved map and spawns. Direct seeded starts use
## the simulation RNG and must resume *after* those draws, before weather.
static func resolve(first: Dictionary, second: Dictionary, settings: Dictionary) -> Dictionary:
	return resolve_teams([first, second], [0, 1], settings)

## `teams[i]` (0 or 1) is the side of `pilots[i]`. Seat order breaks turn ties,
## so callers interleave the teams. Two seats keep the training draws.
static func resolve_teams(pilots: Array, teams: Array, settings: Dictionary) -> Dictionary:
	if pilots.size() != teams.size() or teams.any(func(team): return team not in [0, 1]):
		return {}
	for team in 2:
		if teams.count(team) < 1 or teams.count(team) > TEAM_LIMIT:
			return {}
	if pilots.any(func(pilot): return pilot.get("controller") not in [LOCAL, CPU]):
		return {}
	var count := pilots.size()
	var rng := RandomNumberGenerator.new()
	var seed_value: int = settings.get("seed", -1)
	if seed_value < 0:
		rng.randomize()
	else:
		rng.seed = seed_value
	var id: String = settings.get("map_id", Maps.DEFAULT)
	var spawns: Array = settings.get("spawns", [])
	var context: Dictionary
	if id.is_empty():
		context = {"map_id": "", "world_width": 1280, "spawns": procedural_spawns(count)}
	elif spawns.size() >= count and Maps.is_available(id):
		context = {"map_id": id, "world_width": int(Maps.get_map(id).world_size.x), "spawns": spawns.slice(0, count)}
	else:
		context = MapChoice.resolve(id, rng, count)
	if context.is_empty():
		return {}
	context.spawns.make_read_only()
	context.make_read_only()
	var participants := pilots.duplicate()
	participants.make_read_only()
	var sides := teams.duplicate()
	sides.make_read_only()
	var config := {
		"seed": rng.seed, "rng_state": rng.state, "map": context,
		"mode": MatchMode.normalize(settings.get("mode", MatchMode.SOLO)),
		"opening": clampi(settings.get("opening", 0), RANDOM_OPENING, count - 1),
		"weather": settings.get("weather", "original"),
		"difficulty": clampi(settings.get("difficulty", 1), 0, 2),
		"participants": participants, "teams": sides,
	}
	config.make_read_only()
	return config

static func procedural_spawns(count: int) -> Array:
	return range(count).map(func(seat): return Vector2(235.0 + 810.0 * seat / (count - 1), 0))

## Adapter for the positional API used by legacy model fixtures.
static func pilot_at(index: int, attributes: Array, bonuses: Array) -> Dictionary:
	return {
		"attributes": attributes[index] if index < attributes.size() and attributes[index] is Array else [],
		"bonuses": bonuses[index] if index < bonuses.size() and bonuses[index] is Array else [],
	}
