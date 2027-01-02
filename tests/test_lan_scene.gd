extends "res://tests/support/suite.gd"
## Lobby list, dialogs and network room driven through the real scene.
const LanRoom = preload("res://scripts/net/lan_room.gd")
const RoomScreen = preload("res://scripts/lan_room_screen.gd")
const LanMatch = preload("res://scripts/net/lan_match.gd")
const Match = preload("res://scripts/match.gd")
const MatchState = preload("res://scripts/net/match_state.gd")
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
	check(scene.menu.start_button.disabled, "Start waits for complete teams")
	scene.menu.size_button.pressed.emit()
	scene.menu.mode_button.pressed.emit()
	scene.menu.cycle_map(1)
	scene.menu.title_input.text = "Sala da turma"
	scene.menu.title_input.focus_exited.emit()
	var state = scene.lan.room.state
	check(state.size == 2 and state.mode != before[1] and state.map != before[0] and state.title == "Sala da turma", "Controls change the room")
	check(scene.menu.size_label.visible and scene.menu.size_label.text == "2 vs 2" and scene.menu.capacity_label.text == "1/4", "Screen follows the room")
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
	scene.lan.show_address()
	check(node("LanAddress").text.is_empty(), "An address that has not answered is not kept")
	scene.lan.go_to("127.0.0.1")
	check(await wait(func(): return scene.menu is RoomScreen), "Typed address enters the room")
	scene.show_lobby()
	scene.lan.show_address()
	check(node("LanAddress").text == "127.0.0.1" and node("LanAddress").get_selected_text() == "127.0.0.1", "Go To offers the last address, ready to be replaced")
	var saved = scene.Options.new(scene.options.path)
	saved.load_options()
	check(saved.lan_address == "127.0.0.1", "The last address survives a restart")
	scene.options.save_value("lan_address", "casa")
	saved.load_options()
	check(saved.lan_address.is_empty(), "A stored value that is not an address is ignored")
	scene.show_menu()
	check(scene.lan.room == null and not scene.menu is RoomScreen, "Training leaves the network")
	check(await wait(func(): return admin.state.members.size() == 1), "Seat is free again")
	admin.close()

## A second computer without a scene: its room, model and steps.
func computer(room: LanRoom) -> Dictionary:
	var other := {"match": null}
	room.started.connect(func(plan):
		var model = Match.new()
		model.start_config(LanMatch.resolve(plan))
		var battle := LanMatch.new(model, plan.pilots.map(func(pilot): return pilot.id), room.my_id(), room.admin)
		battle.send.connect(room.send_all)
		battle.send_to.connect(room.send_to)
		room.battle.connect(battle.receive)
		room.left.connect(battle.leave)
		other.match = battle
		battle.ready())
	return other

func release(room: LanRoom, other: Dictionary) -> void:
	for link in room.started.get_connections():
		room.started.disconnect(link.callable)
	other.clear()

func in_battle() -> bool:
	return scene.screen == "match" and scene.lan.battle != null and scene.lan.battle.running

func skip_loading() -> bool:
	if scene.screen != "loading":
		return false
	scene.loading_elapsed = 99.0
	return true

func same(battle) -> bool:
	return battle.step == scene.lan.battle.step and MatchState.signature(battle.model) == MatchState.signature(scene.model)

func check_battle() -> void:
	scene.show_lobby()
	scene.lan.create()
	var guest := LanRoom.new()
	others = [guest]
	var other := computer(guest)
	guest.join("127.0.0.1", scene.lan.room.port, pilot("Bia"), scene.version())
	await wait(func(): return guest.joined)
	scene.focused = false
	var calls: int = scene.attention_calls
	guest.request("ready", true)
	check(await wait(func(): return not scene.menu.start_button.disabled), "Start opens when everyone is ready")
	check(scene.attention_calls == calls + 1, "The Administrator is called once when the room can start")
	scene.focused = true
	scene.menu.start_button.pressed.emit()
	check(scene.screen == "loading" and scene.loading_view.find_children("SpawnName*", "", false, false).size() == 2, "Loading names every pilot")
	# The guest is ready long before this computer.
	await wait(func(): return other.match != null, 1.0)
	await wait(func(): return false, 0.2)
	skip_loading()
	check(await wait(in_battle), "The match runs when both have loaded")
	var battle = other.match
	var advance := func(): battle.advance(scene.get_process_delta_time())
	check(scene.model.seat == 0 and hud_names(scene) == ["Piloto", "Bia"], "HUD names both pilots")
	scene.set_focused(false)
	check(not scene.paused and scene.root.get_node_or_null("FocusWarning") != null, "Losing focus warns and does not pause")
	scene.set_focused(true)
	check(scene.root.get_node_or_null("FocusWarning") == null, "Coming back removes the warning")
	check(await wait(func():
		advance.call()
		if scene.model.active != 0:
			LanMatch.Actions.new(battle).pass_turn()
		return scene.player_can_act()), "The turn reaches this computer")
	# The key release never arrives from another window.
	scene.begin_charge()
	var charging: bool = scene.aim.charging
	scene.set_focused(false)
	check(charging and not scene.aim.charging, "Losing focus drops the charge")
	scene.aim.tick(scene, 3.0)
	check(scene.model.phase == Match.PHASE_AIM and scene.player_can_act(), "Nothing is fired from another window")
	scene.set_focused(true)
	scene.show_options()
	check(not scene.paused and not scene.player_can_act(), "Options block the controls, not the match")
	scene.close_overlay()
	check(await wait(func():
		advance.call()
		# A request is not a shot yet: both must have been fired and landed.
		if scene.model.phase == Match.PHASE_AIM and scene.model.last_shots.all(func(shot): return not shot.is_empty()):
			return true
		if scene.player_can_act():
			scene.aim.power = 40.0
			scene.shoot()
		var actions := LanMatch.Actions.new(battle)
		if actions.available():
			actions.fire(50.0, 45.0, 0)
		return false, 20.0), "Both computers shoot")
	# A guest may follow up to LanMatch.BUFFER steps behind: this computer waits for it.
	scene.set_process(false)
	check(await wait(func():
		advance.call()
		return same(battle)), "Both see the same match")
	check(battle.repairs == 0, "No computer drifted")
	scene.set_process(true)
	guest.close()
	check(await wait(func(): return scene.overlays.kind == "result"), "The match ends when the other team leaves")
	check(scene.model.winner == 0 and scene.reward > 0, "Who stayed wins")
	check(scene.root.find_child("ResultRematch", true, false) == null, "The rematch belongs to the room")
	scene.lan.leave_result()
	check(scene.menu is RoomScreen and not scene.lan.room.state.playing and scene.lan.room.state.members.size() == 1, "OK returns to the open room")
	release(guest, other)

func hud_names(host) -> Array:
	return range(host.model.actors.size()).map(func(index): return host.HudArt.pilot_name(host.hud_state(), index))

func check_battle_as_guest() -> void:
	scene.show_lobby()
	var admin := LanRoom.new()
	others = [admin]
	admin.host(pilot("Ana"), "Sala da Ana", {"size": 1}, scene.version())
	var other := computer(admin)
	scene.lan.go_to("127.0.0.1")
	await wait(func(): return scene.menu is RoomScreen)
	scene.menu.ready_button.pressed.emit()
	await wait(func(): return admin.state.can_start())
	scene.focused = false
	var calls: int = scene.attention_calls
	admin.start(LanMatch.plan(admin.state, scene.room_rng, func(_equipment): return []))
	check(await wait(skip_loading) and scene.attention_calls == calls + 1, "The guest is called when the match opens")
	scene.focused = true
	check(await wait(func():
		other.match.advance(scene.get_process_delta_time())
		return in_battle()), "The guest plays too")
	check(scene.model.seat == 1 and scene.hud_state().names == ["Ana", "Piloto"], "The guest controls its own seat")
	var before: float = scene.model.actors[1].pos.x
	check(await wait(func():
		other.match.advance(scene.get_process_delta_time())
		if scene.model.active != 1 and other.match.running:
			LanMatch.Actions.new(other.match).pass_turn()
		# Held like the on-screen arrow.
		scene.move_left.toggle_mode = true
		scene.move_left.set_pressed_no_signal(true)
		return absf(scene.model.actors[1].pos.x - before) > 5.0, 8.0), "The guest walks through the Administrator")
	var matches: int = scene.profile.matches
	# The guest alone thinks it won, and loses the Administrator before repair.
	scene.model.actors[0].hp = 0
	check(await wait(func():
		if scene.lan.battle.repairs > 0:
			return true
		other.match.advance(scene.get_process_delta_time())
		return false), "Premature result requests a repair")
	scene.show_result()
	check(scene.overlays.kind != "result", "Unconfirmed result stays hidden")
	admin.close()
	check(await wait(func(): return scene.screen == "lobby") and scene.overlays.kind == "lan", "Administrator gone: the match ends with a reason")
	check(scene.profile.matches == matches and scene.lan.battle == null, "No XP for an interrupted match")
	release(admin, other)
	scene.close_overlay()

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
	await check_battle()
	await check_battle_as_guest()
	var playbacks := audio_playbacks(scene.sound)
	scene.free()
	await await_audio_release(playbacks)
	for path in [PATH, PATH.get_basename() + "-options.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	finish("LAN SCENE CHECKS")
