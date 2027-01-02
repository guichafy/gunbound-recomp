extends "res://tests/support/suite.gd"
## Grub T2 / SS native flight (0x49fd40, 0x486ea0, sweeps 0x49e650 / 0x4857f0):
## every recorded tick comes from running the PE routine in an x86 emulator over
## the same mask (tests/tools/grub_oracle), not from this port.
const Physics = preload("res://scripts/classic_ballistics.gd")
const Flight = preload("res://scripts/grub_flight.gd")

func terrain_from(rows: Array, w: int, h: int) -> PackedByteArray:
	var cells := PackedByteArray()
	cells.resize(w * h)
	for y in h:
		var x := 0
		for run in rows[y]:
			if int(run[0]) != 0:
				for i in int(run[1]):
					cells[y * w + x + i] = 1
			x += int(run[1])
	return cells

func run() -> void:
	Physics.warmup()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/grub_flight_native.json"))
	var masks := {}
	var ticks := 0
	var explosions := 0
	var ricochets := 0
	for scenario in data.scenarios:
		var w := int(scenario.size[0])
		var h := int(scenario.size[1])
		var key := str(int(scenario.seed))
		if not masks.has(key):
			masks[key] = terrain_from(data.terrain[key], w, h)
		var cells: PackedByteArray = masks[key]
		var boxes: Array = scenario.mobiles
		var hit_mobile := func(x: int, y: int) -> bool:
			for box in boxes:
				if x >= int(box[0]) and x <= int(box[2]) and y >= int(box[1]) and y <= int(box[3]):
					return true
			return false
		var init: Dictionary = scenario.init
		var shell := {"fp_pos": Vector2i(int(init.x), int(init.y)), "fp_velocity": Vector2i(int(init.vx), int(init.vy)), "fp_acceleration": Vector2i(int(init.ax), int(init.ay))}
		var kind := int(scenario.kind)
		Flight.begin(shell, kind)
		shell.g_int = Vector2i(int(init.ix), int(init.iy))
		check(int(shell.g_speed) == int(init.speed) and int(shell.g_ctr) == int(init.ctr), "scenario speed cell and counter start equal the spawner's (kind %d)" % kind)
		var tag := "kind %d seed %d shot (%d,%d)@%d/%d" % [kind, int(scenario.seed), int(scenario.shot.x), int(scenario.shot.y), int(scenario.shot.angle), int(scenario.shot.power)]
		for index in scenario.ticks.size():
			var row: Array = scenario.ticks[index].s
			# strict_terrain=false checks the exact PE 0x49fd40/0x486ea0 stride-8 recordings;
			# ADR-191 default strict_terrain=true is verified below in test_strict_terrain().
			var outcome := Flight.tick(shell, cells, w, h, hit_mobile, Callable(), false)
			ticks += 1
			var last: bool = index == scenario.ticks.size() - 1
			if outcome.event == "explode":
				explosions += 1
				check(last and bool(scenario.ticks[index].blast), "%s tick %d: PE detonates here" % [tag, index])
				check(Vector2i(shell.fp_pos) == Vector2i(int(row[0]), int(row[1])) and Vector2i(outcome.position) == Vector2i(int(row[4]), int(row[5])), "%s tick %d: detonation position fp=(%d,%d) int=(%d,%d), PE (%d,%d)/(%d,%d)" % [tag, index, shell.fp_pos.x, shell.fp_pos.y, outcome.position.x, outcome.position.y, int(row[0]), int(row[1]), int(row[4]), int(row[5])])
				break
			if bool(outcome.ricochet):
				ricochets += 1
			Flight.finish_frame(shell)
			var got := [shell.fp_pos.x, shell.fp_pos.y, shell.fp_velocity.x, shell.fp_velocity.y, shell.g_int.x, shell.g_int.y, shell.g_ctr]
			var want := [int(row[0]), int(row[1]), int(row[2]), int(row[3]), int(row[4]), int(row[5]), int(row[6])]
			check(got == want, "%s tick %d: got %s, PE %s" % [tag, index, str(got), str(want)])
			if got != want:
				break
			if outcome.event == "oob":
				check(last and int(row[8]) == 1, "%s tick %d: out-of-map flag" % [tag, index])
				break
			check(not (last and int(scenario.ticks[index].blast)), "%s tick %d: PE detonated but the port kept flying" % [tag, index])
	print("ticks ", ticks, " ricochets ", ricochets, " detonations ", explosions)
	test_strict_terrain()
	finish("GRUB FLIGHT CHECKS")

func test_strict_terrain() -> void:
	var no_mobile := func(_x: int, _y: int) -> bool: return false
	# Thin 1px vertical wall skipped by stride-8 sweep (x=41 between x=10 and x=60).
	var wall := PackedByteArray()
	wall.resize(160 * 160)
	for y in 160:
		wall[y * 160 + 41] = 1
	var shell := {"fp_pos": Vector2i(10 * 256, 80 * 256), "fp_velocity": Vector2i(50 * 256, 0), "fp_acceleration": Vector2i.ZERO}
	Flight.begin(shell, Flight.T2)
	var outcome := Flight.tick(shell, wall, 160, 160, no_mobile)
	check(bool(outcome.ricochet) and int(shell.g_ctr) == 0 and int(shell.fp_velocity.x) < 0, "ADR-191 Grub default strict_terrain bounces off 1px wall instead of tunneling")
	# Rising diagonal skipped by PE pre-increment.
	var diag := PackedByteArray()
	diag.resize(160 * 160)
	diag[76 * 160 + 20] = 1
	var dshell := {"fp_pos": Vector2i(10 * 256, 80 * 256), "fp_velocity": Vector2i(40 * 256, -16 * 256), "fp_acceleration": Vector2i.ZERO}
	Flight.begin(dshell, Flight.T2)
	var doutcome := Flight.tick(dshell, diag, 160, 160, no_mobile)
	check(bool(doutcome.ricochet) and int(dshell.g_ctr) == 0, "ADR-191 Grub default strict_terrain catches rising diagonal terrain")
	# Barrel initial_contact triggers immediate ricochet at the wall coordinate.
	var bshell := {"fp_pos": Vector2i(50 * 256, 80 * 256), "fp_velocity": Vector2i(20 * 256, 0), "fp_acceleration": Vector2i.ZERO}
	Flight.begin(bshell, Flight.T2)
	var boutcome := Flight.tick(bshell, wall, 160, 160, no_mobile, Callable(), true, {"position": Vector2(41, 80)})
	check(bool(boutcome.ricochet) and int(bshell.g_ctr) == 0 and int(bshell.fp_velocity.x) < 0, "ADR-191 Grub initial_contact ricochets off barrel wall")
