extends SceneTree
## Percorre as telas do jogo com "Novos gráficos" desligado ou ligado, grava uma
## imagem de cada e lista as imagens originais que ficaram em memória.
## Uso: -- <off|on> [pasta de saída] [largura ou LxA] [filtro de nome]
const PROFILE := "res://.tools/new-graphics/profile.json"
const Art = preload("res://scripts/design/art.gd")
const Maps = preload("res://scripts/maps.gd")
var out := "res://.tools/cap/"
var only := ""
var sheets: Array[String] = []
var used := {}
var game = null
var count := 0

func _initialize() -> void:
	call_deferred("run")

func collect(folder: String) -> void:
	for name in DirAccess.get_files_at(folder):
		var file := name.trim_suffix(".import").trim_suffix(".remap")
		if file.get_extension() == "png" and folder + "/" + file not in sheets:
			sheets.append(folder + "/" + file)
	for name in DirAccess.get_directories_at(folder):
		if folder + "/" + name != "res://assets/hd":
			collect(folder + "/" + name)

func shot(name: String) -> void:
	for path in sheets:
		if not used.has(path) and ResourceLoader.has_cached(path):
			used[path] = name
	count += 1
	if not only.is_empty() and only not in name:
		return
	for _i in 4:
		if is_instance_valid(game):
			game.fit_front()
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s%02d-%s.png" % [out, count, name])

func wipe() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PROFILE.get_base_dir()))
	for suffix in [".json", "-options.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PROFILE.trim_suffix(".json") + suffix))

func battle(scene, map: String, mode: String, pair: Array) -> void:
	scene.show_menu()
	scene.select_map(map)
	scene.set_room_mode(mode)
	scene.select_vehicle(pair[0])
	scene.select_cpu_vehicle(pair[1])
	scene.begin_loading()
	await shot("loading-" + map)
	scene._tick_loading(10.0)
	scene.model.turn_time = 30.0
	scene.update_hud()
	scene.rig.position = scene.clamp_camera(scene.camera_goal())
	scene.queue_redraw()
	await shot("batalha-%s-%s" % [map, mode])
	if mode == "solo" and map == "cave_a":
		scene.weapon_buttons[1].mouse_entered.emit()
		await shot("batalha-dica")
		scene.weapon_buttons[1].mouse_exited.emit()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var on := args.size() > 0 and args[0] == "on"
	if args.size() > 1:
		out = args[1].trim_suffix("/") + "/"
	var width := int(args[2].get_slice("x", 0)) if args.size() > 2 else 1920
	var window := Vector2i(width, int(args[2].get_slice("x", 1)) if args.size() > 2 and "x" in args[2] else width * 10 / 16)
	only = args[3] if args.size() > 3 else ""
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	root.size = window
	collect("res://assets")
	wipe()
	seed(7)
	if ResourceLoader.exists("res://scenes/launcher.tscn"):
		Art.enabled = on
		var launcher = load("res://scenes/launcher.tscn").instantiate()
		root.add_child(launcher)
		await shot("login")
		launcher.queue_free()
		await process_frame
		root.size = window
		root.content_scale_size = Vector2i(1280, 800)
	var scene = load("res://scenes/main.tscn").instantiate()
	scene.profile = load("res://scripts/profile.gd").new(PROFILE)
	scene.profile.nickname = "Piloto"
	scene.options = load("res://scripts/options.gd").new(PROFILE.trim_suffix(".json") + "-options.json")
	scene.options.new_graphics = on
	scene.sound = load("res://scripts/sound.gd").new()
	scene.sound.muted = true
	root.add_child(scene)
	game = scene
	scene.set_process(false)
	scene.opening = 0
	scene.match_seed = 91
	scene.room_rng.seed = 5
	await shot("lobby")
	scene.show_lobby_settings()
	await shot("lobby-configuracoes")
	scene.overlays.close()
	scene.show_menu()
	await shot("sala")
	scene.set_room_mode("jewel")
	scene.select_vehicle(scene.RoomChoice.RANDOM)
	scene.select_map("random")
	await shot("sala-random")
	scene.set_room_mode("solo")
	scene.menu.open_settings()
	await shot("sala-configuracoes")
	scene.menu.cancel_popup()
	scene.show_help()
	await shot("sala-ajuda")
	scene.overlays.close()
	for id in scene.sprites:
		scene.select_vehicle(id)
		if id in [4, 11]:
			await shot("sala-mobile-%d" % id)
	scene.show_shop()
	for category in 4:
		scene.shop.refresh(category, 0)
		await shot("loja-%d" % category)
	scene.shop.refresh(0, 1)
	for child in scene.shop.cards.get_children():
		if child is Button and scene.shop.modal == null:
			child.pressed.emit()
			break
	scene.shop.open_buy()
	await shot("loja-compra")
	scene.shop.close_buy()
	scene.shop.open_attributes()
	await shot("loja-atributos")
	scene.shop.close_attributes()
	scene.leave_shop()
	var ids := ["cave_a", "miramo_town_a", "nirvana_a", "metropolis_a", "sea_of_hero_a", "adium_root_a", "dragon_a", "cozy_tower_a", "dummy_slope_a", "stardust_a", "meta_mine_a"]
	var index := 0
	for map in ids:
		if Maps.is_available(map):
			index += 1
			await battle(scene, map, "jewel" if index == 2 else "solo", [1 + index, 1 + (index + 7) % 16])
			if index == 1:
				scene.show_options()
				await shot("batalha-opcoes")
				scene.overlays.close()
				scene.show_pause() if scene.has_method("show_pause") else null
				await shot("batalha-pausa")
				scene.overlays.close()
				scene.model.actors[1].hp = 0
				scene.model.check_end()
				scene.consume_events()
				scene.show_result()
				await shot("resultado")
	var list := FileAccess.open(out + "originais.txt", FileAccess.WRITE)
	for path in used:
		list.store_line("%s\t%s" % [path.trim_prefix("res://"), used[path]])
	list.close()
	print("TELAS ", count, " ORIGINAIS ", used.size())
	scene.queue_free()
	await process_frame
	quit()
