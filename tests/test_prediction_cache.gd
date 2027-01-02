extends "res://tests/support/suite.gd"
## Regression suite for ADR-187 simulation caches:
## - Terrain undo-log rollback restores coarse/native masks and metadata bit-for-bit.
## - Snapshot predict_shot matches live predict_shot across SOLO and JEWEL.
## - Flight support cache invalidates on craters, movement, and direct settle_actors().
## - Procedural terrain cache isolates generated arenas.

const Match = preload("res://scripts/match.gd")
const Terrain = preload("res://scripts/terrain.gd")
const Maps = preload("res://scripts/maps.gd")
const FlightSnapshot = preload("res://scripts/flight_snapshot.gd")
const AdukaCombat = preload("res://scripts/aduka_combat.gd")
const Combat = preload("res://scripts/combat.gd")
const MatchMode = preload("res://scripts/match_mode.gd")


func run() -> void:
	terrain_undo_restores_masks()
	snapshot_prediction_matches_live()
	support_cache_tracks_changes()
	procedural_cache_isolation()
	finish("PREDICTION CACHE CHECKS")


func terrain_undo_restores_masks() -> void:
	var live = Terrain.new()
	check(live.load_map(Maps.DEFAULT, false), "Loads default map for undo test")
	live.enable_native()
	check(not live._is_snapshot, "Live terrain is not marked as snapshot")
	var snap = live.collision_copy()
	check(snap._is_snapshot, "collision_copy marks private snapshot")
	var cells_before: PackedByteArray = snap.cells.duplicate()
	var native_before: PackedByteArray = snap.native_cells.duplicate()
	var rev_before: int = snap.revision
	var first_y_before: float = snap.first_solid_y
	var hit_x := -1.0
	var hit_y := 0.0
	var hit2_x := -1.0
	var hit2_y := 0.0
	for candidate in range(120, int(snap.world_size().x) - 120, 20):
		var y: float = snap.surface_at(float(candidate), 0.0)
		if snap.is_void(y):
			continue
		if hit_x < 0.0:
			hit_x = float(candidate)
			hit_y = y
		elif float(candidate) - hit_x >= 120.0:
			hit2_x = float(candidate)
			hit2_y = y
			break
	check(hit_x >= 0.0 and hit2_x >= 0.0, "Default map has two solid columns for undo test")
	snap.begin_undo()
	var removed_circle: int = snap.carve(Vector2(hit_x, hit_y), 38.0)
	var removed_native: int = snap.carve_native(AdukaCombat.crater_spans(Vector2i(int(hit2_x), int(hit2_y)), 52, 100))
	check(removed_circle > 0 and removed_native > 0, "Both carve paths remove solid cells during undo window")
	check(snap.cells != cells_before and snap.native_cells != native_before, "Masks differ while carved")
	check(snap.revision > rev_before, "Revision advances during undo window")
	snap.rollback_undo()
	check(snap.cells == cells_before, "Rollback restores coarse mask bit-for-bit")
	check(snap.native_cells == native_before, "Rollback restores native mask bit-for-bit")
	check(snap.revision == rev_before, "Rollback restores terrain revision")
	check(snap.first_solid_y == first_y_before, "Rollback restores first_solid_y")


func snapshot_prediction_matches_live() -> void:
	for case_spec in [
		{"vehicle": 2, "opponent": 1, "mode": MatchMode.SOLO, "seed": 81, "weapons": [0, 1]},
		{"vehicle": 4, "opponent": 2, "mode": MatchMode.SOLO, "seed": 83, "weapons": [0, 1]},
		{"vehicle": 16, "opponent": 6, "mode": MatchMode.SOLO, "seed": 85, "weapons": [0]},
		{"vehicle": 2, "opponent": 1, "mode": MatchMode.JEWEL, "seed": 7, "weapons": [0, 1]},
	]:
		var model = Match.new()
		model.start(
			int(case_spec.vehicle),
			1,
			int(case_spec.seed),
			Maps.DEFAULT,
			"original",
			null,
			[],
			[],
			[],
			Match.PLAYER,
			int(case_spec.opponent),
			[],
			str(case_spec.mode)
		)
		check(not model.actors.is_empty(), "Starts match fixture for prediction parity")
		var live_cells: PackedByteArray = model.terrain.cells.duplicate()
		var live_native: PackedByteArray = model.terrain.native_cells.duplicate()
		var live_rev: int = model.terrain.revision
		var snap = FlightSnapshot.capture(model)
		var snap_cells: PackedByteArray = snap.terrain.cells.duplicate()
		var snap_native: PackedByteArray = snap.terrain.native_cells.duplicate()
		var snap_rev: int = snap.terrain.revision
		for weapon in case_spec.weapons:
			for angle in [25, 45, 65]:
				for power in [40, 70]:
					var from_live: Dictionary = model.predict_shot(model.active, angle, power, int(weapon))
					var from_snap: Dictionary = snap.predict_shot(snap.active, angle, power, int(weapon))
					check(from_live == from_snap, "Snapshot undo prediction matches live (%s v=%d w=%d a=%d p=%d)" % [str(case_spec.mode), int(case_spec.vehicle), int(weapon), angle, power])
		check(snap.terrain.cells == snap_cells and snap.terrain.native_cells == snap_native and snap.terrain.revision == snap_rev,
			"Snapshot masks and revision are untouched after repeated predictions")
		check(model.terrain.cells == live_cells and model.terrain.native_cells == live_native and model.terrain.revision == live_rev,
			"Live masks and revision are untouched after predictions")
		var plan: Dictionary = model.choose_cpu_shot()
		check(plan.has("angle") and plan.has("power"), "CPU planner completes with snapshot undo")
		check(model.terrain.cells == live_cells and model.terrain.native_cells == live_native and model.terrain.revision == live_rev,
			"CPU search leaves live terrain untouched")


func support_cache_tracks_changes() -> void:
	var model = Match.new()
	model.start(2, 1, 42, "", "original", null, [])
	model.weather.columns.clear()
	model.wind = Vector2.ZERO
	check(model.fire(45.0, 50.0, 0), "Fires shot to test support cache")
	check(not model._support_unchanged(), "fire() invalidates support cache")
	model.advance_projectiles(Combat.STEP)
	check(model._support_unchanged(), "Support cache is warm after settled flight tick")
	var actor0_pos: Vector2 = model.actors[0].pos
	model.terrain.carve(Vector2(actor0_pos.x, actor0_pos.y + model.stance_of(0)), 32.0)
	check(not model._support_unchanged(), "Crater invalidates support cache via terrain revision")
	model.advance_projectiles(Combat.STEP)
	check(float(model.actors[0].pos.y) > float(actor0_pos.y), "Flight tick settles actor into new crater")
	check(not model._support_unchanged(), "Moving actor leaves support cache cold until fixed point is confirmed")
	model.advance_projectiles(Combat.STEP)
	check(model._support_unchanged(), "Support cache warms again after confirming settled fixed point")
	# Direct callers of settle_actors() must still work even if a test edits
	# terrain.cells directly without incrementing terrain.revision.
	var before_manual_y: float = float(model.actors[1].pos.y)
	var col_x := int(floor(float(model.actors[1].pos.x) / Terrain.SCALE))
	var start_row := maxi(0, int(floor((before_manual_y + 10.0) / Terrain.SCALE)))
	for row in range(start_row, mini(model.terrain.HEIGHT, start_row + 24)):
		model.terrain.cells[row * model.terrain.WIDTH + col_x] = 0
	model.settle_actors()
	check(float(model.actors[1].pos.y) > before_manual_y, "Direct settle_actors() honors unversioned mask edits")


func procedural_cache_isolation() -> void:
	var first = Terrain.new()
	first.generate()
	first.enable_native()
	var intact_count: int = first.cells.count(1)
	var intact_native: int = first.native_cells.count(1)
	var removed: int = first.carve(Vector2(640.0, first.surface_at(640.0, 0.0)), 60.0)
	check(removed > 0, "Carving first procedural arena removes cells")
	var second = Terrain.new()
	second.generate()
	second.enable_native()
	check(second.cells.count(1) == intact_count, "Second procedural arena gets uncarved coarse cells")
	check(second.native_cells.count(1) == intact_native, "Second procedural arena gets uncarved native cells")
