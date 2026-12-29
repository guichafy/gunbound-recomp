extends RefCounted
## Whole battle state as plain data (REQ-LAN-4): compares computers and repairs
## one that drifted. Scene, controllers and session identity stay local.

const LOCAL_FIELDS := ["seat", "terrain", "weather", "rng", "session_id", "events", "controllers", "cpu_thinking"]
const SIZE_LIMIT := 48 * 1024 * 1024

static func fields(object: Object) -> Array:
	return object.get_property_list().filter(func(row): return row.usage & PROPERTY_USAGE_SCRIPT_VARIABLE != 0).map(func(row): return str(row.name))

static func _read(object: Object, skipped: Array) -> Dictionary:
	var result := {}
	for key in fields(object):
		if key not in skipped:
			result[key] = object.get(key)
	return result

static func _write(object: Object, data: Dictionary, skipped: Array) -> bool:
	for key in fields(object):
		if key in skipped:
			continue
		if not data.has(key) or typeof(data[key]) != typeof(object.get(key)):
			return false
	for key in fields(object):
		if key not in skipped:
			object.set(key, data[key])
	return true

static func pack(model) -> Dictionary:
	var raw := var_to_bytes({
		"model": _read(model, LOCAL_FIELDS), "weather": _read(model.weather, []),
		"seed": model.rng.seed, "rng": model.rng.state,
		"cells": model.terrain.cells, "native": model.terrain.native_cells,
	})
	return {"size": raw.size(), "bytes": raw.compress(FileAccess.COMPRESSION_ZSTD)}

## False leaves the match as it was, except for unreadable inner data.
static func unpack(model, data) -> bool:
	if not data is Dictionary or not data.get("size") is int or not data.get("bytes") is PackedByteArray:
		return false
	if data.size <= 0 or data.size > SIZE_LIMIT:
		return false
	var raw: PackedByteArray = data.bytes.decompress(data.size, FileAccess.COMPRESSION_ZSTD)
	if raw.size() < 4:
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
	if not _write(model.weather, state.weather, []) or not _write(model, state.model, LOCAL_FIELDS):
		return false
	model.rng.seed = state.seed
	model.rng.state = state.rng
	model.terrain.replace_masks(state.cells, state.native)
	return true

## Short signature of what decides the match. Rounded, because the last digits
## of a sine may differ between systems without changing the game.
static func signature(model) -> int:
	var rows: Array = [model.total_turns, model.active, model.phase, model.winner, model.rng.state, roundi(model.wind.x * 10.0), roundi(model.wind.y * 10.0)]
	for actor in model.actors:
		rows.append([roundi(actor.pos.x * 4.0), roundi(actor.pos.y * 4.0), int(actor.hp), int(actor.shield), roundi(float(actor.ready) * 10.0),
			int(actor.ss_lock), bool(actor.get("jewel_waiting", false)), int(actor.gold_state.gold)])
	rows.append(model.jewel_state.get("scores", []))
	rows.append(model.mines.size())
	rows.append(hash(model.terrain.native_cells))
	return hash(rows)
