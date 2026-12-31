extends "res://tests/support/suite.gd"
## Room rules, search and real local sockets: several computers in one process.
const RoomState = preload("res://scripts/net/room_state.gd")
const LanRoom = preload("res://scripts/net/lan_room.gd")
const Browser = preload("res://scripts/net/lan_browser.gd")
const Ports = preload("res://scripts/net/lan_ports.gd")

var open: Array = []

func pilot(name: String, vehicle: int = 2) -> Dictionary:
	return {"name": name, "rank": 5, "vehicle": vehicle, "items": ["dual"], "equipment": {"0": "head"}}

func pump(until: Callable, limit: float = 4.0) -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < limit * 1000.0:
		for node in open:
			node.poll(0.01)
		if until.call():
			return true
		await create_timer(0.01).timeout
	return false

func check_rules() -> void:
	var room := RoomState.new()
	room.size = 2
	check(room.join(1, pilot("Admin")) and room.join(7, pilot("Bia")) and room.join(8, pilot("Caio")), "Three pilots enter a 2vs2")
	check(room.members.map(func(m): return m.team) == [0, 1, 0], "Each one enters the smaller team")
	check(not room.join(7, pilot("Bia")), "Nobody enters twice")
	for action in [["title", "x"], ["map", "random"], ["mode", "jewel"], ["size", 3]]:
		var before := room.pack()
		check(not room.apply(7, action) and room.pack() == before, "Guest cannot change %s" % action[0])
		check(room.apply(1, action), "Administrator changes %s" % action[0])
	check(room.size == 3 and room.mode == "jewel" and room.map == "random", "Settings stay")
	check(not room.apply(1, ["size", 1]) and room.size == 3, "Size never leaves a pilot out")
	check(room.apply(1, ["size", 2]) and room.next_size() == 3, "Smaller size that still fits")
	check(not room.apply(7, ["team", 0]), "Full team refuses")
	check(not room.can_start(), "Incomplete teams do not start")
	room.join(9, pilot("Duda"))
	check(room.full() and not room.join(10, pilot("Eva")), "Full room refuses")
	check(not room.can_start(), "Waits for Ready")
	for id in [7, 8, 9]:
		room.apply(id, ["ready", true])
	check(room.can_start(), "Complete and ready teams can start")
	for change in [["map", RoomState.Maps.DEFAULT], ["mode", "solo"], ["size", 3]]:
		check(room.apply(1, change) and room.team(1).all(func(member): return not member.ready), "New %s clears Ready" % change[0])
		for id in [7, 8, 9]:
			room.apply(id, ["ready", true])
		room.apply(1, change)
		check(room.find(7).ready, "Same %s keeps Ready" % change[0])
	room.apply(1, ["size", 2])
	for id in [7, 8, 9]:
		room.apply(id, ["ready", true])
	check(room.apply(7, ["vehicle", 5]) and not room.can_start(), "A new mobile asks for a new Ready")
	check(room.leave(8) and not room.leave(8), "Leaving frees the seat once")
	for junk in [null, 3, [], ["ready"], ["ready", 1], ["team", 5], ["team", "a"], ["items", 3], [1, 2], ["size", 9], ["map", "nope"], ["zzz", 1]]:
		check(not room.apply(1, junk), "Rejects malformed request %s" % str(junk))

func check_cleaning() -> void:
	var odd := RoomState.clean_member(4, {"name": "\n\t  ", "rank": "x", "vehicle": 999, "items": "a", "equipment": {"0": 3, 5: "a"}})
	check(odd.name == "Piloto" and odd.items == [] and odd.equipment == {} and odd.vehicle in RoomState.Mobiles.PLAYABLE, "Unknown values get a default")
	check(RoomState.clean_text("a".repeat(500), 20, "").length() == 20, "Long names are cut")
	var copy := RoomState.new()
	var room := RoomState.new()
	room.title = "Sala"
	room.join(1, pilot("Admin"))
	check(copy.unpack(room.pack()) and copy.pack() == room.pack(), "The copy equals the original")
	for junk in [null, {}, {"members": [3], "size": 1, "mode": "solo"}, {"members": [], "size": 40, "mode": "solo"}]:
		check(not copy.unpack(junk) and copy.members.size() == 1, "Broken state is ignored")
	var browser := Browser.new()
	for junk in ["", "{}", "[]", "{\"app\":\"gunbound-recomp\",\"uid\":\"a\"}", "x".repeat(3000)]:
		check(not browser.receive(junk.to_utf8_buffer(), "10.0.0.1") and browser.rooms.is_empty(), "Broken answer is ignored")

func check_direct() -> void:
	var browser := Browser.new()
	var address := "192.168.0.15"
	var previous := {"app": Ports.APP, "uid": "old", "protocol": 3, "version": browser.version,
		"port": Ports.GAME, "open": true, "players": 1, "size": 1}
	browser.receive(JSON.stringify(previous).to_utf8_buffer(), address)
	check(not browser.at(address).compatible, "Protocol 3 cannot join a protocol 4 battle")
	var free := {"address": address, "open": true, "compatible": true, "players": 1, "size": 1}
	for change in [{"players": 2}, {"open": false}, {"compatible": false}]:
		var other := free.merged(change, true)
		browser.rooms = {"free": free, "other": other}
		check(browser.at(address) == free, "Go To keeps the room with space")
		browser.rooms = {"other": other}
		check(browser.at(address, false).is_empty() and browser.at(address) == other, "Wait before reporting an unavailable room")
		browser.rooms.free = free
		check(browser.at(address, false) == free, "Go To accepts a later room with space")

func check_network() -> void:
	var admin := LanRoom.new()
	check(admin.host(pilot("Admin"), "Sala do teste", {"size": 1, "mode": "jewel"}, "9.9") == OK, "Room opens")
	var browser := Browser.new()
	check(browser.start("9.9"), "Search opens")
	var older := Browser.new()
	older.start("9.8")
	open = [admin, browser, older]
	check(await pump(func(): return browser.rooms.has(admin.uid) and older.rooms.has(admin.uid)), "The room shows up by itself")
	var found: Dictionary = browser.rooms.get(admin.uid, {})
	check(found.get("title") == "Sala do teste" and found.get("admin") == "Admin" and found.get("mode") == "jewel" and found.get("players") == 1, "Card tells title, administrator, mode and players")
	check(found.compatible and not older.rooms[admin.uid].compatible, "Another version is marked")
	var second := LanRoom.new()
	check(second.host(pilot("Outro"), "Outra", {}, "9.9") == OK and second.port != admin.port, "Two rooms on the same computer")
	second.close()

	var guest := LanRoom.new()
	open.append(guest)
	check(guest.join("127.0.0.1", found.port, pilot("Bia", 5), "9.9") == OK, "Guest calls")
	check(await pump(func(): return guest.joined), "Guest enters")
	check(guest.state.pack() == admin.state.pack() and guest.me().name == "Bia" and guest.me().team == 1, "Both see the same room")
	guest.request("title", "Minha")
	var starts: Array = []
	var state := admin.state
	admin.changed.connect(func(): starts.append(state.can_start()))
	guest.request("ready", true)
	admin.request("mode", "solo")
	# Reliable delivery puts the vehicle change after the old Ready.
	guest.request("vehicle", 2)
	check(await pump(func(): return guest.me().vehicle == 2 and guest.state.mode == "solo"), "Updated room reaches the guest")
	check(not starts.has(true), "Ready sent before a mode change cannot start the new game")
	guest.request("ready", true)
	check(await pump(func(): return admin.state.can_start()), "Ready arrives")
	check(admin.state.title == "Sala do teste", "Guest title request is refused")
	admin.request("title", "Nova")
	check(await pump(func(): return guest.state.title == "Nova"), "Administrator change reaches the guest")

	var ends := {}
	for data in [["full", "9.9"], ["version", "9.8"]]:
		var late := LanRoom.new()
		late.closed.connect(func(reason): ends[data[0]] = reason)
		open.append(late)
		late.join("127.0.0.1", admin.port, pilot("Caio"), data[1])
		check(await pump(func(): return ends.has(data[0])) and ends.get(data[0]) == data[0], "Refused: %s" % data[0])
	check(admin.state.members.size() == 2, "Refused pilots take no seat")

	guest.close()
	check(await pump(func(): return admin.state.members.size() == 1), "Leaving frees the seat")
	var last := LanRoom.new()
	last.closed.connect(func(reason): ends["last"] = reason)
	open.append(last)
	last.join("127.0.0.1", admin.port, pilot("Duda"), "9.9")
	await pump(func(): return last.joined)
	admin.close()
	check(await pump(func(): return ends.has("last")) and ends.get("last") == "admin_left", "Guests learn the Administrator left")
	check(await pump(func(): return browser.rooms.is_empty(), 1.0) or browser.rooms.size() == 1, "Closed room ages")
	for step in 5:
		browser.poll(1.0)
	check(not browser.rooms.has(admin.uid), "Closed room leaves the list")
	var nobody := LanRoom.new()
	nobody.closed.connect(func(reason): ends["nobody"] = reason)
	nobody.join("127.0.0.1", 27999, pilot("Eva"), "9.9")
	for step in 8:
		nobody.poll(1.0)
	check(ends.get("nobody") == "unreachable", "Silent address gives up")
	browser.stop()
	older.stop()
	open.clear()

func run() -> void:
	check_rules()
	check_cleaning()
	check_direct()
	await check_network()
	finish("LAN ROOM CHECKS")
