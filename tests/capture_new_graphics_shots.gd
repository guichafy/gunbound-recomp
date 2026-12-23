extends SceneTree
## Shots and explosions of the optional redesign (ADR-HD-BETA) at 2560x1440.
## Every instant of the same battle is drawn twice, option off and on, so both
## halves share trajectory, wind and camera. Isolated profile, no sound.
##   Godot --path . --script tests/capture_new_graphics_shots.gd -- <id>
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

func variant(enabled: bool) -> void:
	scene.options.new_graphics = enabled
	scene.apply_mobile_art()

func run() -> void:
	var arguments := OS.get_cmdline_user_args()
	var vehicle := int(arguments[0]) if arguments.size() > 0 else 2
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
	scene.cpu_vehicle = 14 if vehicle == 2 else 2
	scene.room_map_id = "miramo_a" if scene.room_map_id == "random" else scene.room_map_id
	for weapon in 3:
		scene.show_menu()
		scene.start_match()
		scene.model.active = 0
		scene.model.phase = scene.model.PHASE_AIM
		scene.model.actors[0].ss_lock = 0
		# Keep both variants cached, so switching each frame does not reload.
		var started := Time.get_ticks_usec()
		variant(true)
		print("load ms ", (Time.get_ticks_usec() - started) / 1000.0, " vram MB ", int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0))
		var held := [scene.sprite_for(2).placed.duplicate(), scene.sprite_for(14).placed.duplicate(), scene.sprite_for(2).texture, scene.sprite_for(14).texture]
		var fired: bool = scene.model.fire(62.0, 46.0 if vehicle == 2 else 34.0, weapon)
		var quiet := 0
		var frame := 0
		while frame < 170 and quiet < 12:
			scene._process(STEP)
			quiet = quiet + 1 if scene.effects.is_empty() and scene.model.projectiles.is_empty() else 0
			for enabled in [false, true]:
				variant(enabled)
				await shot("%s-%03d-%s" % [["S1", "S2", "SS"][weapon], frame, "on" if enabled else "off"])
			frame += 1
		print(["S1", "S2", "SS"][weapon], " fired ", fired, " frames ", frame, " ", held.size())
	scene.free()
	quit()
