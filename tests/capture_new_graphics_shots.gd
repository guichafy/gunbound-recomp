extends SceneTree
## Shots and explosions of the optional redesign (ADR-HD-BETA) at 2560x1440.
## Every instant of the same battle is drawn twice, option off and on, so both
## halves share trajectory, wind and camera. Isolated profile, no sound.
##   Godot --path . --script tests/capture_new_graphics_shots.gd -- <id> [power] [weapon] [angle]
## Power 0 looks for a shot that hits the enemy (the Nak SS crosses the ground).
## writes .tools/hd-beta/shots/<id>/<S1|S2|SS>-<frame>-<off|on>.jpg at 30 FPS.
const OUT := "res://.tools/hd-beta/shots/"
const PATH := "res://.tools/hd-beta/shots-profile.json"
const STEP := 1.0 / 30.0
var folder := OUT
var scene

func _initialize() -> void:
	call_deferred("run")

func shot(name: String) -> void:
	scene.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var size := image.get_size()
	image = image.get_region(Rect2i(size.x / 4, 0, size.x / 2, size.y))
	image.save_jpg(ProjectSettings.globalize_path(folder + name + ".jpg"), 0.93)

## Coarse sweep over the same prediction the CPU uses.
func aimed(weapon: int) -> Vector2:
	var best := Vector2(62, 34)
	var nearest := INF
	for angle in range(35, 86, 10):
		for power in range(20, 96, 5):
			var end: Dictionary = scene.model.predict_shot(0, float(angle), float(power), weapon)
			var miss: float = Vector2(end.position).distance_to(scene.model.actors[1].pos)
			if miss < nearest:
				nearest = miss
				best = Vector2(angle, power)
	print("aim ", best, " miss ", nearest)
	return best

func variant(enabled: bool) -> void:
	scene.options.new_graphics = enabled
	scene.apply_mobile_art()

func run() -> void:
	var arguments := OS.get_cmdline_user_args()
	var vehicle := int(arguments[0]) if arguments.size() > 0 else 2
	var power := float(arguments[1]) if arguments.size() > 1 else (46.0 if vehicle == 2 else 34.0)
	folder = OUT + str(vehicle) + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	for path in [PATH, PATH.get_basename() + "-options.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.size = Vector2i(2560, 1440)
	scene = load("res://scenes/main.tscn").instantiate()
	scene.profile = load("res://scripts/profile.gd").new(PATH)
	root.add_child(scene)
	scene.sound.muted = true
	scene.set_process(false)
	await process_frame
	scene.vehicle = vehicle
	# Nak keeps its original body, so only the shots differ between the halves.
	scene.cpu_vehicle = 14 if vehicle in [2, 3] else 3
	scene.room_map_id = "miramo_a" if scene.room_map_id == "random" else scene.room_map_id
	var angle := float(arguments[3]) if arguments.size() > 3 else 62.0
	for weapon in ([int(arguments[2])] if arguments.size() > 2 else [0, 1, 2]):
		# Redraw the start until the target fits the cropped view and no weather
		# column hides the shot: the explosion is what this capture is for.
		for attempt in 40:
			scene.show_menu()
			scene.start_match()
			var target: float = scene.model.actors[1].pos.x
			if target > 600.0 and target < 1300.0 and scene.model.weather.columns.is_empty():
				break
		scene.model.active = 0
		scene.model.phase = scene.model.PHASE_AIM
		scene.model.actors[0].ss_lock = 0
		# Keep both variants cached, so switching each frame does not reload.
		var started := Time.get_ticks_usec()
		variant(true)
		print("load ms ", (Time.get_ticks_usec() - started) / 1000.0, " vram MB ", int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0))
		var held := []
		for id in scene.sprites:
			if scene.sprites[id].has_method("set_beta") and scene.sprites[id].beta:
				held.append(load(scene.sprites[id].asset_folder + "/CharacterSpritesheet.png"))
				held.append(scene.sprites[id].texture)
		for id in [scene.vehicle, scene.cpu_vehicle]:
			var art := str(scene.MobileLooks.look(id).get("beta", ""))
			for name in scene.sprite_for(id).beta_shots:
				held.append(load(art + "/" + name))
		var aim := Vector2(angle, power) if power > 0.0 else aimed(weapon)
		var fired: bool = scene.model.fire(aim.x, aim.y, weapon)
		var quiet := 0
		var frame := 0
		while frame < 260 and quiet < 12:
			scene._process(STEP)
			# A satellite fires after its guide is gone, still inside the flight phase.
			var idle: bool = scene.effects.is_empty() and scene.model.projectiles.is_empty()
			quiet = quiet + 1 if idle and scene.model.phase != scene.model.PHASE_FLIGHT else 0
			for enabled in [false, true]:
				variant(enabled)
				await shot("%s-%03d-%s" % [["S1", "S2", "SS"][weapon], frame, "on" if enabled else "off"])
			frame += 1
		print(["S1", "S2", "SS"][weapon], " fired ", fired, " frames ", frame, " ", held.size())
	scene.free()
	quit()
