extends "res://tests/support/suite.gd"
## The same battle on several computers, without sockets: messages travel as
## bytes, late and at each computer's own pace.
const Match = preload("res://scripts/match.gd")
const LanMatch = preload("res://scripts/net/lan_match.gd")
const MatchState = preload("res://scripts/net/match_state.gd")
const RoomState = preload("res://scripts/net/room_state.gd")

var rng := RandomNumberGenerator.new()
var nodes: Array = []
var links: Array = []
var time := 0

func room(size: int, mode: String, vehicles: Array, map: String = "miramo_town_a") -> RoomState:
	var result := RoomState.new()
	result.size = size
	for index in size * 2:
		result.join(1 + index * 10, {"name": "P%d" % index, "rank": 3, "vehicle": vehicles[index % vehicles.size()], "items": ["dual", "teleport", "power_up"], "equipment": {}, "attributes": []})
	result.apply(1, ["mode", mode])
	result.apply(1, ["map", map])
	return result

func post(to: int, from: int, data: Dictionary) -> void:
	# Late but in order, like the reliable channel.
	var at := time + rng.randi_range(1, 4)
	for link in links:
		if link[1] == to and link[2] == from:
			at = maxi(at, link[0])
	links.append([at, to, from, var_to_bytes(data)])

func begin(state: RoomState) -> void:
	nodes.clear()
	links.clear()
	var plan := LanMatch.plan(state, rng, func(_equipment): return [])
	var ids: Array = plan.pilots.map(func(pilot): return pilot.id)
	for index in ids.size():
		var model = Match.new()
		check(model.start_config(LanMatch.resolve(bytes_to_var(var_to_bytes(plan)))), "Computer %d builds the match" % index) if index == 1 else model.start_config(LanMatch.resolve(plan))
		var node := LanMatch.new(model, ids, ids[index], ids[index] == 1)
		nodes.append(node)
		if node.admin:
			node.send.connect(func(data):
				for other in ids.size():
					if ids[other] != 1:
						post(other, 1, data))
			node.send_to.connect(func(id, data): post(ids.find(id), 1, data))
		else:
			node.send.connect(func(data): post(ids.find(1), ids[index], data))
	for node in nodes:
		node.ready()

func frame() -> void:
	time += 1
	var waiting: Array = []
	for link in links:
		if link[0] <= time:
			nodes[link[1]].receive(link[2], bytes_to_var(link[3]))
		else:
			waiting.append(link)
	links = waiting
	for node in nodes:
		node.advance(0.05 if node.admin else rng.randf_range(0.01, 0.12))

## Random but legal play from whichever computer owns the turn.
func play() -> void:
	for node in nodes:
		var model = node.model
		model.events.clear()
		if bool(model.actors[node.seat].get("jewel_waiting", false)) and int(model.actors[node.seat].jewel_respawn_turn) < 0:
			LanMatch.Actions.new(node).choose_respawn(300.0 + rng.randf() * 900.0)
		var actions := LanMatch.Actions.new(node)
		if not actions.available() or rng.randf() < 0.5:
			continue
		match rng.randi_range(0, 9):
			0, 1: actions.move(1 if rng.randf() < 0.5 else -1)
			2: actions.use_item(rng.randi_range(0, 2))
			3: actions.flip()
			4: actions.pass_turn()
			_: actions.fire(rng.randf_range(20.0, 80.0), rng.randf_range(20.0, 95.0), rng.randi_range(0, 2))

func settle() -> void:
	for _index in 60:
		if nodes.all(func(node): return node.step == nodes[0].step) and links.is_empty():
			return
		time += 1
		for link in links:
			nodes[link[1]].receive(link[2], bytes_to_var(link[3]))
		links.clear()
		for node in nodes:
			if not node.admin:
				node.advance(0.25)

func equal() -> bool:
	return nodes.all(func(node): return MatchState.signature(node.model) == MatchState.signature(nodes[0].model) and MatchState.pack(node.model).bytes == MatchState.pack(nodes[0].model).bytes)

func check_play() -> void:
	var fleets := [[1, 2], [3, 4], [5, 6], [7, 8], [9, 10], [11, 12], [13, 14], [15, 16]]
	for index in fleets.size():
		var mode := "jewel" if index % 2 == 1 else "solo"
		begin(room(1, mode, fleets[index].filter(func(id): return id in Match.PLAYABLE_VEHICLES)))
		for _frame in 500:
			frame()
			play()
		settle()
		check(equal(), "Duel %s %s: same result on both" % [mode, fleets[index]])
		check(nodes[0].model.total_turns > 4 and nodes.all(func(node): return node.repairs == 0), "Duel %s %s: no repair in %d turns" % [mode, fleets[index], nodes[0].model.total_turns])
	begin(room(4, "solo", [1, 2, 3, 5, 8, 10, 16, 6]))
	for _frame in 700:
		frame()
		play()
	settle()
	check(equal() and nodes.all(func(node): return node.repairs == 0), "4vs4: eight computers agree after %d turns" % nodes[0].model.total_turns)

func check_repair() -> void:
	begin(room(2, "solo", [1, 6, 5, 10]))
	for _frame in 200:
		frame()
		play()
	nodes[2].model.actors[0].pos.x += 9.0
	nodes[2].model.actors[1].hp -= 50
	nodes[2].model.terrain.carve(Vector2(700, 900), 60.0)
	for _frame in 400:
		frame()
		play()
	settle()
	check(nodes[2].repairs > 0 and nodes[2].repairs < 5, "A computer that drifted asks for the state (%d)" % nodes[2].repairs)
	check(equal(), "It continues equal to the others")
	check(nodes[1].repairs == 0, "The others are not disturbed")
	var before := MatchState.pack(nodes[1].model)
	for junk in [null, {}, {"size": 5, "bytes": PackedByteArray([1, 2])}, {"size": 1 << 40, "bytes": PackedByteArray()}, {"size": 8, "bytes": var_to_bytes([1]).compress(FileAccess.COMPRESSION_ZSTD)}]:
		check(not MatchState.unpack(nodes[1].model, junk), "Refuses a broken state")
	check(MatchState.pack(nodes[1].model) == before, "Broken states change nothing")

func check_rules() -> void:
	begin(room(2, "solo", [2]))
	for _frame in 10:
		frame()
	var model = nodes[0].model
	var idle: int = nodes.map(func(node): return node.seat).filter(func(index): return index != model.active)[0]
	nodes[0].receive(nodes[0].ids[idle], {"type": "act", "turn": model.total_turns, "action": ["fire", 45.0, 50.0, 0]})
	nodes[0].receive(nodes[0].ids[model.active], {"type": "act", "turn": model.total_turns - 1, "action": ["fire", 45.0, 50.0, 0]})
	nodes[0].receive(99, {"type": "act", "turn": model.total_turns, "action": ["pass"]})
	for junk in [null, 3, [], ["leave"], ["fire"], ["fire", "a", 1, 0], ["move", 1, 100.0], ["walk", "x"], [1]]:
		nodes[0].receive(nodes[0].ids[model.active], {"type": "act", "turn": model.total_turns, "action": junk})
	frame()
	check(model.phase == Match.PHASE_AIM and model.total_turns == 1 and int(model.actors[model.active].hp) > 0, "Only a legal command of the active pilot counts")
	var active: int = model.active
	nodes[0].leave(nodes[0].ids[active])
	for _frame in 20:
		frame()
	settle()
	check(model.actors[active].hp == 0 and model.active != active and model.phase == Match.PHASE_AIM, "Who leaves is out and the turn goes on")
	check(equal(), "Everybody sees the same departure")
	for index in 4:
		if index != active and model.teams[index] == model.teams[active]:
			nodes[0].leave(nodes[0].ids[index])
	for _frame in 20:
		frame()
	settle()
	check(model.phase == Match.PHASE_FINISHED and model.winner == 1 - model.teams[active], "A team without pilots loses")
	begin(room(1, "jewel", [2]))
	for _frame in 5:
		frame()
	nodes[0].leave(nodes[0].ids[1])
	for _frame in 5:
		frame()
	settle()
	check(nodes[1].model.phase == Match.PHASE_FINISHED and nodes[1].model.winner == 0, "JEWEL also ends")
	for junk in [null, {}, {"pilots": [], "teams": [], "spawns": [], "seed": 1, "mode": "solo", "map_id": "x"}]:
		check(LanMatch.resolve(junk).is_empty(), "Refuses a broken plan")

func check_turn_boundaries() -> void:
	begin(room(1, "solo", [2]))
	var leader = nodes[0]
	var model = leader.model
	leader.receive(11, {"type": "loaded"})
	leader.advance(LanMatch.STEP)
	var pilot: int = model.active
	leader.receive(leader.ids[pilot], {"type": "act", "turn": 1, "action": ["walk", 1]})
	leader.advance(LanMatch.STEP)
	check(leader.walk == 1, "Walking from the first step continues while held")
	leader.receive(leader.ids[pilot], {"type": "act", "turn": 1, "action": ["walk", 1]})
	leader.receive(leader.ids[pilot], {"type": "act", "turn": 1, "action": ["pass"]})
	leader.advance(LanMatch.STEP)
	check(model.active != pilot and model.movement_left == model.movement_budget(), "Passing never moves the next pilot")
	settle()
	check(model.fire(45.0, 50.0, 0), "Shot in progress")
	Match.MatchMode.leave(model, pilot)
	model.finish_gold_shot()
	check(model.actors[model.active].gold_state.gold == 0, "A disconnect is not a kill for the shot in flight")

	begin(room(2, "jewel", [2]))
	for _frame in 6:
		frame()
	settle()
	leader = nodes[0]
	model = leader.model
	var waiting: int = model.active
	var departed: int = (waiting + 1) % 4
	var computer = nodes[waiting]
	var actions := LanMatch.Actions.new(computer)
	leader.leave(leader.ids[departed])
	leader.receive(leader.ids[waiting], {"type": "act", "turn": 1, "action": ["pass"]})
	leader.advance(LanMatch.STEP)
	settle()
	check(model.current_order().all(func(entry): return entry.actor != departed), "Departed JEWEL seat leaves the queue")
	check(model.active != departed and model.total_turns == 2 and equal(), "No extra JEWEL turn after a disconnect")
	Match.MatchMode.fall(computer.model, waiting)
	check(not actions.choose_respawn(300.0), "A stale turn cannot request a JEWEL return")
	check(LanMatch.Actions.new(computer).choose_respawn(300.0), "A fresh controller can return during another pilot's turn")

func check_sync() -> void:
	begin(room(1, "solo", [2]))
	var leader = nodes[0]
	var guest = nodes[1]
	for _frame in 6:
		frame()
	settle()
	var model = guest.model
	var before := MatchState.pack(model)
	leader.model.weather.random_cursor += 1
	var invalid := MatchState.pack(leader.model)
	var raw: Dictionary = bytes_to_var(invalid.bytes.decompress(invalid.size, FileAccess.COMPRESSION_ZSTD))
	var actor: Dictionary = raw.model.actors[0]
	raw.model.actors[0] = {"vehicle": actor.vehicle, "pos": actor.pos}
	var partial := var_to_bytes(raw)
	check(not MatchState.unpack(model, {"size": partial.size(), "bytes": partial.compress(FileAccess.COMPRESSION_ZSTD)}), "Incomplete actor cannot replace a live pilot")
	check(MatchState.pack(model) == before, "Incomplete actor leaves the local state intact")
	raw.model.actors[0] = actor
	raw.model.erase("active")
	var bytes := var_to_bytes(raw)
	check(not MatchState.unpack(model, {"size": bytes.size(), "bytes": bytes.compress(FileAccess.COMPRESSION_ZSTD)}) and MatchState.pack(model) == before, "Rejected repair preserves the weather too")
	leader.model.weather.random_cursor -= 1
	model.actors[0].facing *= -1
	check(MatchState.signature(model) != MatchState.signature(leader.model), "A different firing direction needs repair")
	model.actors[0].facing *= -1
	model.events.clear()
	model.actors[0].hp = 0
	leader.advance(0.05)
	settle()
	check(guest.repairs == 1 and not model.events.any(func(event): return event.type == "finished"), "A guest cannot award an unconfirmed result")
	leader.advance(0.05)
	settle()
	check(model.phase == Match.PHASE_AIM and equal(), "An early local finish recovers the live match")

	guest.receive(1, {"type": "steps", "until": guest.step + 1, "commands": [false], "checks": []})
	guest.advance(LanMatch.STEP)
	check(guest.step == leader.step and guest.repairs == 2, "Malformed command batch cannot advance the clock")
	guest.receive(1, {"type": "state", "step": guest.step, "walk": 0, "data": {}})
	check(guest.sync_failed, "Unusable repair reports failure instead of waiting forever")

func check_final() -> void:
	begin(room(1, "solo", [2]))
	for _frame in 6:
		frame()
	settle()
	var leader = nodes[0]
	var guest = nodes[1]
	guest.model.events.clear()
	guest.model.actors[0].gold_state.gold = 100
	leader.leave(leader.ids[1])
	leader.advance(0.05)
	settle()
	leader.advance(0.05)
	check(guest.step == leader.step and equal(), "Final correction freezes both computers at the same step")
	check(guest.repairs == 1 and guest.model.events.filter(func(event): return event.type == "finished").size() == 1, "Exactly one confirmed result after final repair")

func check_plan() -> void:
	var plan := LanMatch.plan(room(1, "solo", [2]), rng, func(_equipment): return [])
	for change in [{"rank": null}, {"id": 1}, {"vehicle": 999}]:
		var invalid := plan.duplicate(true)
		invalid.pilots[1].merge(change, true)
		check(LanMatch.resolve(invalid).is_empty(), "Invalid pilot rejected before loading: %s" % str(change))
	plan.spawns[0] = Vector2.INF
	check(LanMatch.resolve(plan).is_empty(), "Nonfinite spawn rejected before loading")

func run() -> void:
	rng.seed = 77
	check_play()
	check_repair()
	check_rules()
	check_turn_boundaries()
	check_sync()
	check_plan()
	check_final()
	finish("LAN MATCH CHECKS")
