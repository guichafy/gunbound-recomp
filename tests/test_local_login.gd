extends "res://tests/support/suite.gd"
const Accounts = preload("res://scripts/local_accounts.gd")
const Launcher = preload("res://scripts/launcher.gd")
const Store = preload("res://scripts/json_store.gd")
const PASS := "P@ssword1"

func run() -> void:
	for area in [Rect2i(0, 0, 1024, 620), Rect2i(-1920, 70, 1920, 950), Rect2i(100, 0, 720, 1280)]:
		var rect := Launcher.window_rect(area)
		check(area.encloses(rect) and rect.size.y < area.size.y, "Login fits the usable area")
		check((rect.get_center() - area.get_center()).length() < 2, "Login centered on its own screen")
		check(absf(rect.size.aspect() - Launcher.SIZE.aspect()) < 0.003, "Login keeps its aspect")
	var expected := "5348b896c38efa0f757d444412655cb358fbf3bfc0f33f27533b214b482f1dcc"
	check(Accounts.verifier(PASS, "0123456789abcdef".to_utf8_buffer()).hex_encode() == expected,
		"PBKDF2 matches hashlib.pbkdf2_hmac with 600000 iterations")
	var directory := "res://.tools/login-test-%s" % Crypto.new().generate_random_bytes(8).hex_encode()
	var accounts := Accounts.new(directory)
	DirAccess.make_dir_recursive_absolute(accounts.base)
	var legacy := accounts.base.path_join("profile.json")
	Store.write_atomic(legacy, {"nickname": "OldName", "xp": 720})
	Store.write_atomic(accounts.base.path_join("profile-options.json"), {"sfx": 10})
	for id in ["", "../foo", "a b", "hi", "1234567890123"]:
		check(accounts.submit(id, PASS, true).error == Accounts.ID_HINT, "Reject invalid ID")
	check(accounts.submit("Pilot", " ", true).error == Accounts.PASSWORD_HINT, "Password required")
	check(accounts.submit("Pilot", PASS, false).error == Accounts.INVALID, "No implicit registration")
	var entry: String = ProjectSettings.get_setting("application/run/main_scene")
	check(entry == "res://scenes/launcher.tscn", "Desktop starts in the launcher")
	var login = load(entry).instantiate()
	login.accounts = accounts
	root.add_child(login)
	current_scene = login
	await process_frame
	check(login.password.secret and login.confirmation.secret, "Passwords are masked")
	login.options.pressed.emit()
	login.language.select(1)
	login.language.item_selected.emit(1)
	login.back.pressed.emit()
	check(TranslationServer.get_locale() == "en", "Cancelling the language preview restores English")
	login.options.pressed.emit()
	login.remember.button_pressed = true
	login.start.pressed.emit()
	login.back.pressed.emit()
	login.username.text = "Pilot_01"
	login.password.text = PASS
	login.start.pressed.emit()
	check(not login.worker.is_started() and login.confirmation.visible, "Password confirmation required")
	login.confirmation.text = PASS
	login.start.pressed.emit()
	check(login.start.disabled and not login.username.editable, "No second submit while busy")
	await wait_for_submit(login)
	check(login.page == Launcher.Page.LOGIN and login.password.text.is_empty(), "Creation returns to login")
	var path := accounts.base.path_join("accounts/id-pilot_01")
	var credentials = Store.read_dict(path.path_join("login.json"))
	check(credentials != null and not JSON.stringify(credentials).contains(PASS), "No plaintext password")
	check(accounts.submit("PILOT_01", PASS, true).error == Accounts.DUPLICATE, "IDs ignore case")
	check(accounts.submit("Pilot_01", "other-pass", false).error == Accounts.INVALID, "Wrong password denied")
	check(accounts.submit("Second", PASS, true).get("id") == "Second", "Second account created")
	var second := accounts.base.path_join("accounts/id-second")
	check(Store.read_dict(second.path_join("login.json")).salt != credentials.salt, "Independent salts")
	check(not FileAccess.file_exists(second.path_join("profile.json")) and
		not FileAccess.file_exists(second.path_join("profile-options.json")), "Only first account inherits old data")
	var reopened := Accounts.new(directory)
	var other := reopened.submit("SECOND", PASS, false)
	check(other.path == second.path_join("profile.json"), "Second ID reopens from its own disk record")
	Store.write_atomic(second.path_join("login.json"), {"version": 1, "id": "Second", "salt": "bad"})
	check(reopened.submit("Second", PASS, false).error == Accounts.INVALID, "Reject damaged login data")
	login.accounts = reopened
	login.username.text = "pilot_01"
	login.password.text = PASS
	login.password.text_submitted.emit(PASS)
	await wait_for_submit(login)
	await process_frame
	var game = current_scene
	if game == null or not game is Node2D:
		check(false, "Game Start opens the game")
		finish("LOCAL LOGIN CHECKS")
		return
	game.set_process(false)
	game.sound.muted = true
	check(game.screen == "lobby" and game.lobby.nickname == "Pilot_01", "Lobby displays registered casing")
	check(root.content_scale_size == Vector2i(1280, 800), "Game viewport restored")
	check(game.profile.xp == 720 and game.options.sfx == 10, "First ID retains existing progress and options")
	check(game.profile.path == path.path_join("profile.json"), "Account save path selected")
	check(Store.read_dict(legacy).nickname == "OldName", "Original save untouched")
	var saved = Store.read_dict(accounts.base.path_join("launcher.json"))
	check(saved.id == "Pilot_01" and not JSON.stringify(saved).contains(PASS), "Remember only the ID")
	game.show_lobby_settings()
	check(not game.overlays.settings_popup.nickname_input.editable, "Lobby protects the signed-in ID")
	game.close_overlay()
	game.show_menu()
	check(game.menu.player_name.text == "Pilot_01" and not game.menu.nickname_input.editable, "Room keeps ID")
	game.begin_loading()
	check(game.loading_config.participants[0].name == "Pilot_01", "Loading freezes the authenticated ID")
	var audio := audio_playbacks(game.sound)
	game.queue_free()
	await process_frame
	await await_audio_release(audio)
	for folder in [path, second, accounts.base.path_join("accounts"), accounts.base]:
		for file in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	finish("LOCAL LOGIN CHECKS")

func wait_for_submit(login) -> void:
	var deadline := Time.get_ticks_msec() + 15000
	while is_instance_valid(login) and login.worker.is_started() and Time.get_ticks_msec() < deadline:
		await process_frame
	check(Time.get_ticks_msec() < deadline, "Login worker completes")
