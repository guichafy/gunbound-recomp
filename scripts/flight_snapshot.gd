extends RefCounted
## Closed copy of the state the flight loop reads.
## capture copies persistent state (including placed mines); arm initializes
## the proposed shot and derives its presentation volleys from its own shells.
## A new Match field stays out of prediction until explicitly handled here.

const FLIGHT_FIELDS := [
	"terrain", "actors", "teams", "controllers", "total_turns", "mode", "jewel_state", "wind", "weather",
	"active", "turn_time", "shot_actor", "shot_weapon", "shot_elapsed", "projectiles", "phase",
	"flight_elapsed", "events", "resolve_wait", "shot_gold", "mines", "volleys", "battle_effects", "satellites", "spark_tick"
]

static func capture(source):
	return _capture_with_terrain(source, source.terrain.collision_copy())

## Reuses a private snapshot terrain under begin_undo/rollback_undo so CPU aim
## searches do not duplicate megabytes of collision masks per grid cell.
static func capture_for_prediction(source):
	var terrain = source.terrain if source.terrain._is_snapshot else source.terrain.collision_copy()
	return _capture_with_terrain(source, terrain)

static func _capture_with_terrain(source, terrain_ref):
	# get_script() avoids load() here: the CPU search calls this from a worker,
	# and loading a script off the main thread deadlocks the resource loader.
	var sim = source.get_script().new()
	sim.controllers = source.controllers.duplicate()
	sim.teams = source.teams.duplicate()
	sim.total_turns = source.total_turns
	sim.turn_time = source.turn_time
	sim.mode=source.mode
	sim.jewel_state=source.jewel_state.duplicate(true)
	sim.map_id=source.map_id
	sim.winner=source.winner
	sim.terrain = terrain_ref
	sim.actors = source.actors.duplicate(true)
	sim.shot_gold = source.shot_gold.duplicate(true)
	sim.wind = source.wind
	sim.weather = source.weather.copy()
	sim.spark_tick=source.spark_tick
	sim.mines = source.mines.duplicate(true)
	sim.battle_effects = source.battle_effects.duplicate(true)
	sim.satellites = source.satellites.duplicate(true)
	return sim

## Build `shells` with sim.shot_shells(), or capture after the live call: it also
## stamps the aim zone of the shot on its shooter.
static func arm(sim, shot_actor: int, shot_weapon: int, shells: Array) -> void:
	sim.shot_gold = {}
	sim.active = shot_actor
	sim.record_shot(shot_weapon)
	sim.projectiles = shells
	sim.volleys = sim.second_volley(shells)
	sim.phase = sim.PHASE_FLIGHT
	sim.flight_elapsed = 0.0
	sim.events = []
	sim.resolve_wait = 0.0
	sim.invalidate_support_cache()
