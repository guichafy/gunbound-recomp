extends SceneTree
## In-game QA of the optional redesign (ADR-HD-BETA) at 2560x1440: the same
## paused battle and the room with the option off and on. Isolated profile.
##   Godot --path . --script tests/capture_mobiles_hd_beta.gd
const OUT := "res://docs/mobiles-hd-beta/"
const PATH := "res://.tools/hd-beta/capture-profile.json"
var scene

func _initialize() -> void:
	call_deferred("run")

func shot(name: String) -> void:
	scene.queue_redraw()
	for frame in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(OUT + name + ".png"))
	print(name, " ", image.get_size(), " vram MB ", int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0))

func both(name: String) -> void:
	for enabled in [false, true]:
		scene.options.new_graphics = enabled
		scene.apply_options()
		await shot(name + ("-beta" if enabled else "-original"))

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.tools/hd-beta"))
	for path in [PATH, PATH.get_basename() + "-options.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.size = Vector2i(2560, 1440)
	scene = load("res://scenes/main.tscn").instantiate()
	scene.profile = load("res://scripts/profile.gd").new(PATH)
	root.add_child(scene)
	scene.sound.muted = true
	await process_frame
	scene.show_lobby_settings()
	await shot("settings")
	scene.close_overlay()
	scene.vehicle = 2
	scene.cpu_vehicle = 14
	scene.show_menu()
	await both("room")
	scene.start_match()
	for frame in 20:
		await process_frame
	scene.paused = true
	for index in 2:
		scene.rig.manual = true
		scene.rig.position = scene.clamp_camera(scene.model.actors[index].pos - Vector2(640, 400))
		await both("battle-%s" % ["bigfoot", "dragon"][index])
	scene.free()
	quit()
