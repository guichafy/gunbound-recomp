extends "res://tests/support/suite.gd"
## Lobby list, dialogs and network room driven through the real scene.
const LanRoom = preload("res://scripts/net/lan_room.gd")
const RoomScreen = preload("res://scripts/lan_room_screen.gd")
const PATH := "res://.tools/lan-scene/profile.json"
var scene
var others: Array = []

func wait(until: Callable, limit: float = 5.0) -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < limit * 1000.0:
		for other in others:
			other.poll(0.01)
		if until.call():
			return true
		await process_frame
	return false

func pilot(name: String) -> Dictionary:
	return {"name": name, "rank": 3, "vehicle": 5, "items": ["dual"], "equipment": {}}

func node(name: String):
	return scene.root.find_child(name, true, false)

func check_admin() -> void:
	var before := [scene.room_map_id, scene.room_mode]
	scene.lobby.create_button.pressed.emit()
	node("CreateLan").pressed.emit()
	check(scene.screen == "menu" and scene.menu is RoomScreen and scene.lan.in_room(), "Create opens the network room")
	check(not scene.menu.size_button.disabled and scene.menu.title_input.visible and scene.menu.start_button.visible, "Administrator gets the room controls")
	check(scene.menu.start_button.disabled, "Start waits for the network battle")
	scene.menu.size_button.pressed.emit()
	scene.menu.mode_button.pressed.emit()
	scene.menu.cycle_map(1)
	scene.menu.title_input.text = "Sala da turma"
	scene.menu.title_input.focus_exited.emit()
	var state = scene.lan.room.state
	check(state.size == 2 and state.mode != before[1] and state.map != before[0] and state.title == "Sala da turma", "Controls change the room")
	check(scene.menu.size_button.text == "2 vs 2" and scene.menu.capacity_label.text == "1/4", "Screen follows the room")
	check([scene.room_map_id, scene.room_mode] == before, "Training choices stay apart")
	for name in ["Bia", "Caio", "Duda"]:
		var guest := LanRoom.new()
		others.append(guest)
		guest.join("127.0.0.1", scene.lan.room.port, pilot(name), scene.version())
		check(await wait(func(): return guest.joined), "%s enters" % name)
	check(scene.menu.anchors().size() == 4 and scene.shown_mobiles().size() == 4, "Every pilot has a figure")
	check(scene.menu.seats[4].name.text == "Bia" and not scene.menu.seats[4].ready.visible, "Guest sits on team B, not ready")
	for guest in others:
		guest.request("ready", true)
	check(await wait(func(): return state.can_start()) and scene.menu.seats[4].ready.visible, "Ready shows on the seat")
	scene.lan.show_room()
	check(scene.lan.in_room() and scene.menu.room == state, "Rebuilding the screen keeps the room")
	scene.show_lobby()
	check(scene.lan.room == null, "Leaving closes the room")
	check(await wait(func(): return others.all(func(guest): return not guest.active())), "Guests are released")
	others.clear()

func check_guest() -> void:
	var admin := LanRoom.new()
	others = [admin]
	admin.host(pilot("Ana"), "Sala da Ana", {"size": 2}, scene.version())
	var older := LanRoom.new()
	others.append(older)
	older.host(pilot("Velho"), "Antiga", {"size": 1}, "0.0.1")
	check(await wait(func(): return scene.lobby.listed.size() == 2), "Rooms appear in the lobby by themselves")
	check(scene.lobby.join_button.disabled, "Join needs a choice")
	node("Room_" + older.uid).pressed.emit()
	await process_frame
	check(not scene.lobby.join_button.disabled, "Choice enables Join")
	scene.lobby.join_button.pressed.emit()
	check(scene.overlays.kind == "lan" and scene.lan.room == null, "Other version explains instead of joining")
	scene.close_overlay()
	node("Room_" + admin.uid).pressed.emit()
	await process_frame
	scene.lobby.join_button.pressed.emit()
	var trying: bool = scene.lan.room != null and scene.overlays.kind == "lan"
	scene.close_overlay()
	scene.lan.poll(0.0)
	check(trying and scene.lan.room == null and scene.screen == "lobby", "Closing the message gives up joining")
	scene.lobby.join_button.pressed.emit()
	check(await wait(func(): return scene.menu is RoomScreen), "Guest reaches the room")
	check(not scene.paused and not scene.overlays.is_open(), "Joining closes the message")
	check(scene.menu.title_label.text == "Sala da Ana" and scene.menu.size_button.disabled and scene.menu.mode_button.disabled and not scene.menu.title_input.visible, "Guest sees but does not change the room")
	check(scene.menu.ready_button.visible and not scene.menu.start_button.visible, "Guest has Ready, not Start")
	scene.menu.pick_vehicle(8)
	scene.menu.ready_button.pressed.emit()
	check(await wait(func(): return admin.state.members[1].vehicle == 8 and admin.state.members[1].ready), "Mobile and Ready reach the Administrator")
	scene.menu.team_button.pressed.emit()
	check(await wait(func(): return admin.state.members[1].team == 0) and not admin.state.members[1].ready, "Changing team asks for a new Ready")
	admin.close()
	check(await wait(func(): return scene.screen == "lobby") and scene.overlays.kind == "lan", "Closed room returns to the lobby with a reason")
	scene.close_overlay()

func check_address() -> void:
	others[1].close()
	var admin := LanRoom.new()
	others = [admin]
	admin.host(pilot("Ana"), "Sala da Ana", {"size": 2}, scene.version())
	node("GoTo").pressed.emit()
	node("LanAddress").text_submitted.emit("casa")
	check(scene.overlays.kind == "lan" and scene.lan.direct.is_empty(), "Invalid address is explained")
	scene.lan.go_to("127.0.0.1")
	check(await wait(func(): return scene.menu is RoomScreen), "Typed address enters the room")
	scene.show_menu()
	check(scene.lan.room == null and not scene.menu is RoomScreen, "Training leaves the network")
	check(await wait(func(): return admin.state.members.size() == 1), "Seat is free again")
	admin.close()

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PATH.get_base_dir()))
	for path in [PATH, PATH.get_basename() + "-options.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	scene = load("res://scenes/main.tscn").instantiate()
	scene.profile = load("res://scripts/profile.gd").new(PATH)
	root.add_child(scene)
	scene.sound.muted = true
	await check_admin()
	await check_guest()
	await check_address()
	var playbacks := audio_playbacks(scene.sound)
	scene.free()
	await await_audio_release(playbacks)
	for path in [PATH, PATH.get_basename() + "-options.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	finish("LAN SCENE CHECKS")
