extends RefCounted
## Main-thread input bound to one controller, session and turn. A command is
## stamped when issued, so submitting it later never refreshes its identity.
const Config = preload("res://scripts/match_config.gd")

var _model
var _actor: int
var _controller: String
var _session: String
var _turn: int

func _init(model, actor: int, controller: String = Config.LOCAL) -> void:
	_model = model
	_actor = actor
	_controller = controller
	_session = model.session_id
	_turn = model.total_turns

func _current() -> bool:
	return not _session.is_empty() and _session == _model.session_id and _turn == _model.total_turns \
		and _actor >= 0 and _actor < _model.actors.size() and _controller == _model.controllers[_actor]

func available() -> bool:
	return _current() and _model.can_act(_actor)

func command(action: Array) -> Dictionary:
	if not _current():
		return {}
	return {"session": _session, "actor": _actor, "turn": _turn,
		"sequence": _model.next_command[_actor], "action": action.duplicate()}

func submit(input: Dictionary) -> bool:
	if not _current() or not input.get("session") is String or input.session != _session:
		return false
	if not input.get("actor") is int \
			or input.actor != _actor or not input.get("turn") is int or input.turn != _turn \
			or not input.get("sequence") is int or input.sequence != _model.next_command[_actor]:
		return false
	# A pass can synchronously start a new turn with fresh counters.
	var counters: Array = _model.next_command
	if not _apply(input.get("action")):
		return false
	counters[_actor] += 1
	return true

func _apply(action) -> bool:
	# A waiting pilot may select a return during the other actor's turn.
	match action:
		["respawn", var x]:
			return _controller == Config.LOCAL and _number(x) and _model.choose_respawn(_actor, x)
	if not _model.can_act(_actor):
		return false
	match action:
		["fire", var angle, var power, var weapon]:
			return _number(angle) and _number(power) and weapon is int and _model.fire(angle, power, weapon)
		["item", var slot]:
			return slot is int and _model.use_item(slot)
		["move", var direction, var delta]:
			if not _number(direction) or not _number(delta) or is_zero_approx(direction) or delta <= 0.0:
				return false
			_model.move_actor(direction, delta)
		["flip"]:
			_model.flip_actor()
		["pass"]:
			_model.pass_turn()
		_:
			return false
	return true

static func _number(value) -> bool:
	return (value is float or value is int) and is_finite(value)

func fire(angle: float, power: float, weapon: int) -> bool:
	return submit(command(["fire", angle, power, weapon]))

func use_item(slot: int) -> bool:
	return submit(command(["item", slot]))

func move(direction: float, delta: float) -> bool:
	return submit(command(["move", direction, delta]))

func flip() -> bool:
	return submit(command(["flip"]))

func pass_turn() -> bool:
	return submit(command(["pass"]))

func choose_respawn(x: float) -> bool:
	return submit(command(["respawn", x]))
