extends RefCounted
## Local input for one actor and one turn. A delayed CPU plan must not act
## on a later turn, even if the same actor opens a rematch on the same model.
## Only use this on the main thread. The worker receives a flight snapshot.

var _model
var _actor: int
var _turn: int

func _init(model, actor: int) -> void:
	_model = model
	_actor = actor
	_turn = model.turn_serial

func available() -> bool:
	return _turn == _model.turn_serial and _model.can_act(_actor)

func fire(angle: float, power: float, weapon: int) -> bool:
	return available() and _model.fire(angle, power, weapon)

func use_item(slot: int) -> bool:
	return available() and _model.use_item(slot)

func move(direction: float, delta: float) -> void:
	if available():
		_model.move_actor(direction, delta)

func flip() -> void:
	if available():
		_model.flip_actor()

func pass_turn() -> void:
	if available():
		_model.pass_turn()
