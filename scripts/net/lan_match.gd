extends RefCounted
## Same battle on every computer (REQ-LAN-4). The Administrator decides at which
## step each command happens; the others repeat the same steps. At each turn the
## results are compared, and a computer that drifted receives the whole state.
const Match = preload("res://scripts/match.gd")
const MatchConfig = preload("res://scripts/match_config.gd")
const MatchMode = preload("res://scripts/match_mode.gd")
const TurnActions = preload("res://scripts/turn_actions.gd")
const MatchState = preload("res://scripts/net/match_state.gd")
const RoomChoice = preload("res://scripts/room_choice.gd")
const STEP := 1.0 / 60.0
## Steps a guest may hold before it hurries, and the most it runs per frame.
const BUFFER := 6
const HURRY := 90
const START_LIMIT := 25.0
## A command without an answer frees the controls again.
const ANSWER_LIMIT := 1.5
const ACTIONS := {"fire": 4, "item": 2, "flip": 1, "pass": 1, "respawn": 2, "walk": 2}

## Data to send: to every computer (Administrator) or to the Administrator.
signal send(data: Dictionary)
signal send_to(id: int, data: Dictionary)

var model
var admin := false
## Seat -> room id, in turn-tie order. Seats of who left stay in the list.
var ids: Array = []
var seat := 0
var step := 0
var walk := 0
var running := false
## Repairs asked by this computer, for tests and diagnosis.
var repairs := 0
var _loaded := {}
var _waited := 0.0
var _time := 0.0
var _incoming: Array = []
var _left: Array = []
var _commands: Array = []
var _checks: Array = []
var _known := 0
var _turn := -1
var _repairing := false
var _asked := {}
var _closed := false
var _final := {}

# ------------------------------------------------------------------- start

## Everything the computers need to build the same match.
static func plan(room, rng: RandomNumberGenerator, bonuses: Callable) -> Dictionary:
	var pilots: Array = []
	var teams: Array = []
	for index in room.size:
		for team in 2:
			var member: Dictionary = room.team(team)[index]
			var kind: int = member.vehicle
			if kind == RoomChoice.RANDOM:
				kind = RoomChoice.roll(rng)
			pilots.append({"id": member.id, "name": member.name, "rank": member.rank, "vehicle": kind, "items": member.items.duplicate(),
				"equipment": member.equipment.duplicate(), "attributes": member.attributes.duplicate(), "bonuses": bonuses.call(member.equipment)})
			teams.append(team)
	var context: Dictionary = MatchConfig.MapChoice.resolve(room.map, rng, pilots.size())
	if context.is_empty():
		return {}
	return {"pilots": pilots, "teams": teams, "seed": rng.randi(), "mode": room.mode, "map_id": context.map_id, "spawns": context.spawns}

static func resolve(data) -> Dictionary:
	if not data is Dictionary or not data.get("pilots") is Array or not data.get("teams") is Array or not data.get("spawns") is Array:
		return {}
	if not data.get("seed") is int or data.seed < 0 or not data.get("mode") is String or not data.get("map_id") is String:
		return {}
	if data.spawns.size() != data.pilots.size() or data.spawns.any(func(point): return not point is Vector2):
		return {}
	if not MatchConfig.Maps.is_available(data.map_id):
		return {}
	var pilots: Array = []
	for row in data.pilots:
		if not row is Dictionary or not row.get("vehicle") is int or not row.get("id") is int:
			return {}
		for key in ["items", "attributes", "bonuses"]:
			if not row.get(key) is Array:
				return {}
		if not row.get("equipment") is Dictionary or not row.get("name") is String:
			return {}
		pilots.append(MatchConfig.participant(row.vehicle, MatchConfig.LOCAL, row))
	return MatchConfig.resolve_teams(pilots, data.teams, {"seed": data.seed, "mode": data.mode, "map_id": data.map_id,
		"spawns": data.spawns, "opening": MatchConfig.RANDOM_OPENING, "weather": "original"})

func _init(match_model, order: Array, my_id: int, leading: bool) -> void:
	model = match_model
	ids = order
	seat = ids.find(my_id)
	admin = leading

## This computer built the match and can begin.
func ready() -> void:
	if admin:
		_loaded[ids[seat]] = true
	else:
		send.emit({"type": "loaded"})

# ---------------------------------------------------------------- commands

## Player input. The Administrator's own commands wait for the same queue.
func request(action: Array) -> void:
	if admin:
		_incoming.append([seat, model.total_turns, action])
	else:
		send.emit({"type": "act", "turn": model.total_turns, "action": action})

## Somebody left the room: the mobile leaves the match.
func leave(id: int) -> void:
	if ids.has(id):
		_loaded[id] = true
		_left.append(ids.find(id))

static func valid(action) -> bool:
	return action is Array and not action.is_empty() and action[0] is String and ACTIONS.get(action[0], -1) == action.size()

func receive(from: int, data: Dictionary) -> void:
	match data.get("type"):
		"loaded" when admin:
			if ids.has(from):
				_loaded[from] = true
		"act" when admin:
			if ids.has(from) and data.get("turn") is int and valid(data.get("action")) and _incoming.size() < 256:
				_incoming.append([ids.find(from), data.turn, data.action])
		"repair" when admin:
			if ids.has(from):
				_asked[from] = true
		"steps" when not admin:
			if data.get("until") is int and data.get("commands") is Array and data.get("checks") is Array and data.until >= _known:
				_known = data.until
				_commands.append_array(data.commands)
				_checks.append_array(data.checks)
				if data.get("final") is Dictionary:
					_final = data.final
					_repair(_final)
		"state" when not admin:
			_repair(data)

func _apply(index: int, action) -> bool:
	if not action is Array or action.is_empty():
		return false
	if action[0] == "leave":
		return MatchMode.leave(model, index)
	if not valid(action):
		return false
	if action[0] == "walk":
		if index != model.active or not action[1] is int:
			return false
		walk = clampi(action[1], -1, 1)
		return true
	var actions := TurnActions.new(model, index)
	return actions.submit(actions.command(action))

# ------------------------------------------------------------------- steps

func advance(delta: float) -> void:
	if admin:
		_lead(delta)
	else:
		_follow(delta)

func _lead(delta: float) -> void:
	if not running:
		_waited += delta
		running = ids.all(func(id): return _loaded.has(id)) or _waited > START_LIMIT
		return
	_time = minf(_time + delta, 0.25)
	var commands: Array = []
	var checks: Array = []
	var before := step
	while _time >= STEP:
		_time -= STEP
		for index in _left:
			if _apply(index, ["leave"]):
				commands.append([step, index, ["leave"]])
		_left.clear()
		for row in _incoming:
			if row[1] == model.total_turns and _apply(row[0], row[2]):
				commands.append([step, row[0], row[2]])
		_incoming.clear()
		if _run_step():
			checks.append([step, MatchState.signature(model)])
	if step != before and not _closed:
		var message := {"type": "steps", "until": step, "commands": commands, "checks": checks}
		if model.phase == Match.PHASE_FINISHED:
			# Last word: nobody answers a repair after the match.
			_closed = true
			message.final = _state()
		send.emit(message)
	for id in _asked:
		send_to.emit(id, _state())
	_asked.clear()

func _state() -> Dictionary:
	return {"type": "state", "step": step, "walk": walk, "turn": _turn, "data": MatchState.pack(model)}

func _follow(delta: float) -> void:
	if _repairing or _known == 0:
		return
	running = true
	_time = minf(_time + delta, 0.25)
	# Normal pace; a computer left behind runs faster until it catches up.
	var count := int(_time / STEP)
	_time -= count * STEP
	var behind := _known - step
	if behind - count > BUFFER:
		count = mini(HURRY, count + ceili((behind - count - BUFFER) / 4.0))
	for _index in mini(count, behind):
		while not _commands.is_empty() and _commands[0] is Array and int(_commands[0][0]) <= step:
			var row: Array = _commands.pop_front()
			if row.size() != 3 or not row[1] is int or not _apply(row[1], row[2]):
				_ask_repair()
				return
		_run_step()
		while not _checks.is_empty() and int(_checks[0][0]) <= step:
			if _checks.pop_front()[1] != MatchState.signature(model):
				_ask_repair()
				return

func _run_step() -> bool:
	if walk != 0:
		if model.can_act(model.active):
			model.move_actor(float(walk), STEP)
		else:
			walk = 0
	model.tick(STEP)
	step += 1
	var now: int = model.total_turns if model.phase != Match.PHASE_FINISHED else -2
	if now == _turn:
		return false
	_turn = now
	walk = 0
	return true

func _ask_repair() -> void:
	_repairing = true
	repairs += 1
	if not _final.is_empty():
		_repair(_final)
		return
	send.emit({"type": "repair"})

func _repair(data: Dictionary) -> void:
	if not _repairing or not data.get("step") is int or not data.get("walk") is int or not data.get("turn") is int:
		return
	var turn_before: int = model.total_turns
	var finished_before: bool = model.phase == Match.PHASE_FINISHED
	if not MatchState.unpack(model, data.get("data")):
		return
	# The scene missed what happened in between: tell it where we are now.
	if model.phase == Match.PHASE_FINISHED and not finished_before:
		model.events.append({"type": "finished", "winner": model.winner})
	elif model.total_turns != turn_before:
		model.events.append({"type": "turn", "actor": model.active})
	step = data.step
	walk = data.walk
	_turn = data.turn
	_known = maxi(_known, step)
	_commands = _commands.filter(func(row): return int(row[0]) >= step)
	_checks = _checks.filter(func(row): return int(row[0]) > step)
	_repairing = false

# ------------------------------------------------------------------- input

## Same face as TurnActions, for the pilot of this computer.
class Actions extends RefCounted:
	var _match
	var _turn: int
	var _sent := {}
	var _walk := 0

	func _init(lan_match) -> void:
		_match = lan_match
		_turn = lan_match.model.total_turns

	func _waiting() -> bool:
		return not _sent.is_empty() and _sent.sequence == _match.model.next_command[_match.seat] and Time.get_ticks_msec() - _sent.at < ANSWER_LIMIT * 1000.0

	func available() -> bool:
		return _match.running and _turn == _match.model.total_turns and _match.model.can_act(_match.seat) and not _waiting()

	func _request(action: Array) -> bool:
		if not available():
			return false
		_sent = {"sequence": _match.model.next_command[_match.seat], "at": Time.get_ticks_msec()}
		_match.request(action)
		return true

	func fire(angle: float, power: float, weapon: int) -> bool:
		return _request(["fire", angle, power, weapon])

	func use_item(slot: int) -> bool:
		return _match.model.can_use_item(_match.seat, slot) and _request(["item", slot])

	func flip() -> bool:
		return _request(["flip"])

	func pass_turn() -> bool:
		return _request(["pass"])

	## Only changes of direction travel; the match walks at its own pace.
	func move(direction: float, _delta: float = 0.0) -> bool:
		var next := int(signf(direction))
		if next == _walk or (next != 0 and not available()):
			return false
		_walk = next
		_match.request(["walk", next])
		return true

	func choose_respawn(x: float) -> bool:
		_match.request(["respawn", x])
		return true
