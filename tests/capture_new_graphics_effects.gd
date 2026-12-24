extends SceneTree
## Itens, clima, Thor e tiros em movimento com "Novos gráficos" desligado ou ligado.
## Uso: -- <off|on> [pasta de saída]
const PROFILE := "res://.tools/new-graphics/efeitos.json"
var out := "res://.tools/cap/"
var view
var shots := 0

func _initialize() -> void:
	call_deferred("run")

func snap(name: String) -> void:
	view.update_hud()
	view.queue_redraw()
	for _i in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	shots += 1
	root.get_texture().get_image().save_png("%sefeito-%s.png" % [out, name])

func advance(seconds: float) -> void:
	for _i in int(seconds / 0.05):
		view._process(0.05)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 1:
		out = args[1].trim_suffix("/") + "/"
	for folder in [out, PROFILE.get_base_dir()]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	root.size = Vector2i(1920, 1200)
	seed(3)
	view = load("res://scenes/main.tscn").instantiate()
	view.profile = load("res://scripts/profile.gd").new(PROFILE)
	view.options = load("res://scripts/options.gd").new(PROFILE.trim_suffix(".json") + "-options.json")
	view.options.new_graphics = args.size() > 0 and args[0] == "on"
	view.options.items = ["dual", "teleport", "power_up", "energy_up_1"]
	view.sound = load("res://scripts/sound.gd").new()
	view.sound.muted = true
	root.add_child(view)
	view.set_process(false)
	view.show_menu()
	view.select_vehicle(2)
	view.select_cpu_vehicle(4)
	view.opening = 0
	view.match_seed = 91
	view.start_match()
	advance(1.2)
	view.item_bar.press(view, 0)
	advance(0.3)
	await snap("dual")
	var previous: String = view.model.weather.queue[0].type
	view.model.weather.queue[0].type = "ignorance"
	advance(0.1)
	await snap("item-locked")
	view.model.weather.queue[0].type = previous
	view.model.actors[0].turn_item = ""
	view.item_bar.disabled_until_turn = false
	view.use_item(1)
	view.aim.weapon = 1
	view.aim.angle = 28.0
	view.aim.power = 30.0
	view.shoot()
	advance(0.45)
	await snap("sinalizador")
	for _i in 200:
		view._process(0.05)
		if not view.item_art.flames.is_empty():
			break
	advance(0.2)
	await snap("teleporte")
	view.model.start(2, 1, 42, "miramo_town_a", "all", null, [], [], [], 0, 4)
	view.art.reset(view.model.actors)
	view.weather_art.reset(view.Maps.get_map(view.model.map_id))
	view.model.weather.calendar = [0, 1, 2, 3, 4, 5, 6, 0]
	view.model.weather.last_turn = -1
	view.model.weather.columns.clear()
	view.model.weather.thor.transition_turn = -1
	for category in 7:
		view.model.total_turns = category * 2
		view.model.begin_turn()
		view.consume_events()
		view.rig.manual = category == 4
		if category == 4:
			view.rig.position = view.rig.fit(view.model.terrain, view.model.weather.thor.pos - Vector2(640, 150))
			view.model.thor_strike(view.model.actors[1].pos + Vector2(0, 30))
			view.consume_events()
		for _i in 8:
			view._process(1.0 / 60)
		await snap("clima-%d-%s" % [category, view.model.weather.queue[0].type])
	print("EFEITOS ", shots)
	for suffix in [".json", "-options.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PROFILE.trim_suffix(".json") + suffix))
	quit()
