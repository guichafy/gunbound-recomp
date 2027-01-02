extends RefCounted
## Whole battle state as plain data (REQ-LAN-4): compares computers and repairs
## one that drifted. Scene, controllers and session identity stay local.

const LOCAL_FIELDS := ["seat", "terrain", "weather", "rng", "session_id", "events", "controllers", "cpu_thinking", "_support_revision", "_support_state"]
const SIZE_LIMIT := 48 * 1024 * 1024

static func fields(object: Object) -> Array:
	return object.get_property_list().filter(func(row): return row.usage & PROPERTY_USAGE_SCRIPT_VARIABLE != 0).map(func(row): return str(row.name))

static func _read(object: Object, skipped: Array) -> Dictionary:
	var result := {}
	for key in fields(object):
		if key not in skipped:
			result[key] = object.get(key)
	return result

static func _matches(object: Object, data: Dictionary, skipped: Array) -> bool:
	for key in fields(object):
		if key in skipped:
			continue
		if not data.has(key) or typeof(data[key]) != typeof(object.get(key)):
			return false
	return true

static func _write(object: Object, data: Dictionary, skipped: Array) -> void:
	for key in fields(object):
		if key not in skipped:
			object.set(key, data[key])

static func pack(model) -> Dictionary:
	var raw := var_to_bytes({
		"model": _read(model, LOCAL_FIELDS), "weather": _read(model.weather, []),
		"seed": model.rng.seed, "rng": model.rng.state,
		"cells": model.terrain.cells, "native": model.terrain.native_cells,
	})
	return {"size": raw.size(), "bytes": raw.compress(FileAccess.COMPRESSION_ZSTD)}

## Validate both objects before mutating either one.
static func unpack(model, data) -> bool:
	if not data is Dictionary or not data.get("size") is int or not data.get("bytes") is PackedByteArray:
		return false
	if data.size <= 0 or data.size > SIZE_LIMIT:
		return false
	var raw: PackedByteArray = data.bytes.decompress(data.size, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != data.size or raw.size() < 4:
		return false
	var state = bytes_to_var(raw)
	if not state is Dictionary:
		return false
	for key in ["model", "weather"]:
		if not state.get(key) is Dictionary:
			return false
	if not state.get("seed") is int or not state.get("rng") is int or not state.get("cells") is PackedByteArray or not state.get("native") is PackedByteArray:
		return false
	if state.cells.size() != model.terrain.cells.size() or state.native.size() != model.terrain.native_cells.size():
		return false
	if not _matches(model.weather, state.weather, []) or not _matches(model, state.model, LOCAL_FIELDS):
		return false
	var next: Dictionary = state.model
	if next.map_id != model.map_id or next.mode != model.mode or next.teams != model.teams or next.difficulty != model.difficulty:
		return false
	var count: int = model.actors.size()
	if next.active < 0 or next.active >= count or next.actors.size() != count or next.next_command.size() != count or next.last_shots.size() != count:
		return false
	for index in count:
		if not _valid_actor(next.actors[index], model.actors[index]):
			return false
	_write(model.weather, state.weather, [])
	_write(model, next, LOCAL_FIELDS)
	model.rng.seed = state.seed
	model.rng.state = state.rng
	model.terrain.replace_masks(state.cells, state.native)
	model.invalidate_support_cache()
	return true

static func _valid_actor(actor, local: Dictionary) -> bool:
	if not actor is Dictionary or actor.get("vehicle") != local.vehicle:
		return false
	for key in ["pos", "facing", "hp", "max_hp", "shield", "max_shield", "ready", "turns", "ss_lock", "items", "turn_item", "shield_pause", "true_aim",
			"attributes", "gold_state", "native_resistance", "jewel_mode", "jewel_waiting", "jewel_respawn_turn", "jewel_respawn_x",
			"jewel_fall_turn", "jewel_shot_ticks", "jewel_return_ticks"]:
		if typeof(actor.get(key)) != typeof(local[key]):
			return false
	if not actor.pos.is_finite() or actor.items.size() != local.items.size() or not actor.gold_state.get("gold") is int:
		return false
	for slot in actor.items.size():
		var item = actor.items[slot]
		if not item is Dictionary or item.get("id") != local.items[slot].id or not item.get("used") is bool:
			return false
	return true

## Short signature of what decides the match. Rounded, because the last digits
## of a sine may differ between systems without changing the game.
static func signature(model) -> int:
	var scale: float = model.TurnTable.TICKS_PER_DELAY
	var rows: Array = [model.total_turns, model.active, model.phase, model.winner, model.rng.state,
		roundi(model.clock * scale), roundi(model.wind.x * 10.0), roundi(model.wind.y * 10.0)]
	for actor in model.actors:
		rows.append([roundi(actor.pos.x * 4.0), roundi(actor.pos.y * 4.0), int(actor.hp), int(actor.shield), int(actor.shield_pause), roundi(float(actor.ready) * scale),
			actor.facing, actor.ss_lock, actor.items, actor.turn_item, actor.get("left", false), actor.gold_state,
			actor.native_resistance, actor.get("invulnerable", false), actor.jewel_waiting, actor.jewel_respawn_turn, actor.jewel_respawn_x,
			actor.jewel_fall_turn, actor.jewel_shot_ticks, actor.jewel_return_ticks])
	rows.append(model.next_command)
	var weather = model.weather
	var thor: Dictionary = weather.thor
	rows.append([weather.period, weather.last_turn, weather.calendar, weather.random_table, weather.random_cursor,
		weather.crt_seed, weather.wind_angle, weather.wind_force, weather.next_wind_force, weather.next_wind_delta,
		weather.queue[0].type, weather.columns, weather.next_id, thor.active, thor.pos, thor.level, thor.xp])
	for mine in model.mines:
		var state: Dictionary = mine.duplicate()
		for key in ["previous_pos", "slope", "age", "mine_ticks", "state", "state_tick", "state_age"]:
			state.erase(key)
		state.debt = roundi(float(mine.get("debt", 0.0)) * 1000.0)
		rows.append(state)
	var jewels: Dictionary = model.jewel_state
	if not jewels.is_empty():
		rows.append([jewels.scores, jewels.teams, jewels.finished, jewels.rng, jewels.turn, jewels.terrain_owner, roundi(jewels.clock * 1000.0)])
		for entity in jewels.entities:
			# A drop from the normal pose changes who gets credit for the jewel.
			rows.append([entity.slot, entity.type, entity.pos, entity.damage, entity.resistance, entity.owner,
				entity.drop, entity.removed, entity.drift, entity.fall, entity.get("jd_motion_debt", 0),
				entity.pose, entity.pose_tick if entity.pose == "damage" else 0])
	rows.append(hash(model.terrain.cells))
	rows.append(hash(model.terrain.native_cells))
	return hash(rows)
