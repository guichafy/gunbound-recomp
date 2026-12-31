extends RefCounted
## A room in progress, as Administrator (server) or guest. The guest sends
## requests; the Administrator applies them and sends the whole room back.
const Ports = preload("res://scripts/net/lan_ports.gd")
const RoomState = preload("res://scripts/net/room_state.gd")
const Browser = preload("res://scripts/net/lan_browser.gd")
const CONNECT_LIMIT := 6.0
const HELLO_LIMIT := 5.0

signal changed
## Reasons: "admin_left", "unreachable", "full", "version", "playing", "closed".
signal closed(reason: String)
## Battle messages, for LanMatch.
signal battle(from: int, data: Dictionary)
## The Administrator started a match with this plan (also emitted there).
signal started(plan: Dictionary)
signal left(id: int)

var state := RoomState.new()
var uid := ""
var version := ""
var port := 0
var admin := false
var joined := false
var _pilot := {}
var _peer: ENetMultiplayerPeer = null
var _answer := PacketPeerUDP.new()
var _elapsed := 0.0
var _strangers := {}

func active() -> bool:
	return _peer != null

func my_id() -> int:
	return _peer.get_unique_id() if _peer != null else 0

func me() -> Dictionary:
	return state.find(my_id())

func host(pilot: Dictionary, title: String, settings: Dictionary, game_version: String) -> Error:
	version = game_version
	for index in Ports.COUNT:
		if _answer.bind(Ports.SEARCH + index, "0.0.0.0") != OK:
			continue
		var peer := ENetMultiplayerPeer.new()
		# Room for pilots that will only hear "full".
		if peer.create_server(Ports.GAME + index, 16) == OK:
			_listen(peer)
			port = Ports.GAME + index
			admin = true
			joined = true
			uid = Crypto.new().generate_random_bytes(8).hex_encode()
			state.title = RoomState.clean_text(title, RoomState.TITLE_LIMIT, "Gunbound")
			state.size = clampi(int(settings.get("size", 1)), 1, RoomState.MAX_SIZE)
			state.join(RoomState.ADMIN, pilot)
			for key in ["map", "mode"]:
				if settings.has(key):
					state.apply(RoomState.ADMIN, [key, settings[key]])
			return OK
		_answer.close()
	return ERR_CANT_CREATE

func join(address: String, room_port: int, pilot: Dictionary, game_version: String) -> Error:
	version = game_version
	_pilot = pilot
	_elapsed = 0.0
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address, room_port)
	if error == OK:
		_listen(peer)
	return error

func _listen(peer: ENetMultiplayerPeer) -> void:
	_peer = peer
	_peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE
	_peer.peer_connected.connect(_on_connected)
	_peer.peer_disconnected.connect(_on_disconnected)

func close() -> void:
	if _peer != null:
		_peer.peer_connected.disconnect(_on_connected)
		_peer.peer_disconnected.disconnect(_on_disconnected)
		_peer.close()
	_peer = null
	_answer.close()
	joined = false

func _end(reason: String) -> void:
	close()
	closed.emit(reason)

## Asks for a change; the room answers with the new state. Guests see it when
## the Administrator confirms.
func request(key: String, value) -> void:
	if not joined:
		return
	if admin:
		if state.apply(RoomState.ADMIN, [key, value]):
			_publish()
	else:
		_send(RoomState.ADMIN, {"type": "request", "action": [key, value], "rules": state.rules()})

func poll(delta: float) -> void:
	if _peer == null:
		return
	_peer.poll()
	while _peer != null and _peer.get_available_packet_count() > 0:
		var from := _peer.get_packet_peer()
		var packet := _peer.get_packet()
		if packet.size() > (Ports.PACKET_LIMIT if admin else Ports.STATE_LIMIT):
			continue
		# bytes_to_var never builds objects.
		var data = bytes_to_var(packet)
		if data is Dictionary:
			_receive(from, data)
	if _peer == null:
		return
	if admin:
		_answer_search()
		for id in _strangers.keys():
			_strangers[id] += delta
			if _strangers[id] > HELLO_LIMIT:
				_strangers.erase(id)
				_peer.disconnect_peer(id)
	elif not joined:
		_elapsed += delta
		if _elapsed > CONNECT_LIMIT or _peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
			_end("unreachable")
	elif _peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		_end("admin_left")

func _answer_search() -> void:
	for _packet in 32:
		if _answer.get_available_packet_count() <= 0:
			return
		var question = Browser.parse(_answer.get_packet())
		if question == null or question.get("ask") != "rooms":
			continue
		_answer.set_dest_address(_answer.get_packet_ip(), _answer.get_packet_port())
		_answer.put_packet(JSON.stringify(card()).to_utf8_buffer())

## What the lobby shows.
func card() -> Dictionary:
	return {"app": Ports.APP, "protocol": Ports.PROTOCOL, "version": version, "uid": uid, "port": port,
		"title": state.title, "admin": state.find(RoomState.ADMIN).name, "map": state.map, "mode": state.mode,
		"size": state.size, "players": state.members.size(), "open": not state.playing}

func _on_connected(id: int) -> void:
	# A silent Wi-Fi drop is noticed before ENet's half minute, but a computer
	# busy loading or dragging its window for some seconds stays.
	_peer.get_peer(id).set_timeout(0, 10000, 15000)
	if admin:
		_strangers[id] = 0.0
	elif id == RoomState.ADMIN:
		_send(id, {"type": "hello", "protocol": Ports.PROTOCOL, "version": version, "pilot": _pilot})

func _on_disconnected(id: int) -> void:
	if admin:
		_strangers.erase(id)
		if state.leave(id):
			left.emit(id)
			_publish()
	elif id == RoomState.ADMIN and _peer != null:
		# Leave ENet's own callback before closing it.
		_end.call_deferred("admin_left" if joined else "unreachable")

func _receive(from: int, data: Dictionary) -> void:
	if admin:
		match data.get("type"):
			"hello":
				_welcome(from, data)
			"request":
				# Ready may already be in flight when the Administrator changes the room.
				if data.get("action") is Array and data.action == ["ready", true] and data.get("rules") != state.rules():
					return
				if state.apply(from, data.get("action")):
					_publish()
			_:
				if state.playing and not state.find(from).is_empty():
					battle.emit(from, data)
	elif from == RoomState.ADMIN:
		match data.get("type"):
			"room":
				if state.unpack(data.get("room")):
					joined = not state.find(my_id()).is_empty()
					changed.emit()
			"refuse":
				_end(str(data.get("reason")) if data.get("reason") in ["full", "version", "playing"] else "closed")
			"start":
				if data.get("plan") is Dictionary:
					started.emit(data.plan)
			_:
				battle.emit(from, data)

func _welcome(id: int, data: Dictionary) -> void:
	if not state.find(id).is_empty():
		return
	var reason := ""
	if data.get("protocol") != Ports.PROTOCOL or data.get("version") != version:
		reason = "version"
	elif state.playing:
		reason = "playing"
	elif not state.join(id, data.get("pilot")):
		reason = "full"
	if not reason.is_empty():
		# The guest hangs up; the hello limit covers one that does not.
		_send(id, {"type": "refuse", "reason": reason})
		return
	_strangers.erase(id)
	_publish()

func _publish() -> void:
	send_all({"type": "room", "room": state.pack()})
	changed.emit()

func start(plan: Dictionary) -> void:
	if not admin or not state.can_start():
		return
	state.set_playing(true)
	_publish()
	send_all({"type": "start", "plan": plan})
	started.emit(plan)

## The battle ended here. The room opens again on the Administrator's word.
func finish() -> void:
	if admin and state.playing:
		state.set_playing(false)
		_publish()

## Administrator: every guest. Guest: the Administrator.
func send_all(data: Dictionary) -> void:
	if not admin:
		_send(RoomState.ADMIN, data)
		return
	for member in state.members:
		if int(member.id) != RoomState.ADMIN:
			_send(member.id, data)

func send_to(id: int, data: Dictionary) -> void:
	_send(id, data)

func _send(id: int, data: Dictionary) -> void:
	if _peer == null:
		return
	# Several pilots may drop in the same poll, before ENet reports each one.
	var target := _peer.get_peer(id)
	if target == null or target.get_state() != ENetPacketPeer.STATE_CONNECTED:
		return
	_peer.set_target_peer(id)
	_peer.put_packet(var_to_bytes(data))
