extends RefCounted
## Finds rooms on the local network (REQ-LAN-2). It asks every second and the
## Administrator's computer answers, so only that one needs an open port.
const Ports = preload("res://scripts/net/lan_ports.gd")
const RoomState = preload("res://scripts/net/room_state.gd")
const MatchMode = preload("res://scripts/match_mode.gd")
const ASK_EVERY := 1.0
const FORGET_AFTER := 3.5

signal changed

var socket := PacketPeerUDP.new()
var version := ""
## uid -> {uid, address, port, title, admin, map, mode, size, players, open, compatible, age}
var rooms := {}
## Typed addresses, for networks that block broadcast.
var direct: Array[String] = []
var wait := 0.0

func start(game_version: String) -> bool:
	version = game_version
	wait = 0.0
	if socket.bind(0, "0.0.0.0") != OK:
		return false
	socket.set_broadcast_enabled(true)
	return true

func stop() -> void:
	socket.close()
	rooms.clear()

static func local_addresses() -> Array[String]:
	var result: Array[String] = []
	for address in IP.get_local_addresses():
		if address.count(".") == 3 and not address.begins_with("127.") and not address.begins_with("169.254."):
			result.append(address)
	return result

## The system does not tell the mask; home networks use /24. The general
## broadcast covers the others on the main interface.
func targets() -> Array[String]:
	var result: Array[String] = ["127.0.0.1", "255.255.255.255"]
	for address in local_addresses():
		var network := address.substr(0, address.rfind(".")) + ".255"
		if network not in result:
			result.append(network)
	for address in direct:
		if address not in result:
			result.append(address)
	return result

func ask() -> void:
	var question := JSON.stringify({"app": Ports.APP, "ask": "rooms"}).to_utf8_buffer()
	for address in targets():
		for index in Ports.COUNT:
			socket.set_dest_address(address, Ports.SEARCH + index)
			socket.put_packet(question)

func poll(delta: float) -> void:
	if not socket.is_bound():
		return
	wait -= delta
	if wait <= 0.0:
		wait = ASK_EVERY
		ask()
	var dirty := false
	for _packet in 64:
		if socket.get_available_packet_count() <= 0:
			break
		var packet := socket.get_packet()
		dirty = receive(packet, socket.get_packet_ip()) or dirty
	for uid in rooms.keys():
		rooms[uid].age += delta
		if rooms[uid].age > FORGET_AFTER:
			rooms.erase(uid)
			dirty = true
	if dirty:
		changed.emit()

func receive(packet: PackedByteArray, address: String) -> bool:
	var data = parse(packet)
	if data == null or not data.get("uid") is String or data.uid.is_empty() or data.uid.length() > 32:
		return false
	for key in ["port", "size", "players", "protocol"]:
		if not data.get(key) is float:
			return false
	if data.port < 1 or data.port > 65535 or (not rooms.has(data.uid) and rooms.size() >= 64):
		return false
	var room := {
		"uid": data.uid, "address": address, "port": int(data.port),
		"title": RoomState.clean_text(data.get("title"), RoomState.TITLE_LIMIT, "?"),
		"admin": RoomState.clean_text(data.get("admin"), RoomState.NAME_LIMIT, "?"),
		"map": RoomState.clean_map(data.get("map")), "mode": MatchMode.normalize(str(data.get("mode", ""))),
		"size": clampi(int(data.size), 1, RoomState.MAX_SIZE), "players": clampi(int(data.players), 0, RoomState.MAX_SIZE * 2),
		"open": data.get("open") == true, "compatible": int(data.protocol) == Ports.PROTOCOL and str(data.get("version", "")) == version,
		"age": 0.0,
	}
	var before: Dictionary = rooms.get(room.uid, {})
	if not before.is_empty():
		# The same room answers through several addresses: keep the first.
		room.address = before.address if address not in direct else address
		before = before.duplicate()
		before.age = 0.0
	rooms[room.uid] = room
	return before != room

## Rooms in a stable order, so the list does not jump while it refreshes.
func listed(waiting_only: bool = false) -> Array:
	var result: Array = rooms.values()
	if waiting_only:
		result = result.filter(func(room): return room.open and room.players < room.size * 2)
	result.sort_custom(func(a, b): return a.uid < b.uid)
	return result

## Asks one typed address at once. What was known about it must answer again,
## so a room that just closed is not taken for the one being looked for.
func seek(address: String) -> void:
	direct.assign([address])
	wait = 0.0
	for uid in rooms.keys():
		if rooms[uid].address == address:
			rooms.erase(uid)

func at(address: String, allow_unavailable: bool = true) -> Dictionary:
	var found := {}
	for room in rooms.values():
		if room.address != address:
			continue
		if room.compatible and room.open and room.players < room.size * 2:
			return room
		if allow_unavailable and (found.is_empty() or room.compatible):
			found = room
	return found

static func parse(packet: PackedByteArray):
	if packet.size() > 2048:
		return null
	var json := JSON.new()
	if json.parse(packet.get_string_from_utf8()) != OK or not json.data is Dictionary or json.data.get("app") != Ports.APP:
		return null
	return json.data
