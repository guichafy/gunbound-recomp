extends "res://tests/support/suite.gd"
func run() -> void:
	var sprites := [load("res://scripts/bigfoot_sprite.gd").new(),load("res://scripts/mage_sprite.gd").new()]
	for sprite in sprites:
		check(sprite.hd_rig.has_method("avatar_transform"), "Rig has body-pivot registration")
	if failures == 0:
		# C# RiderPivot idle(3,5)/(5,6), contact-pivot31/32, hull49/46.
		var centers := [Vector2(180.0/49.0,-1560.0/49.0),Vector2(300.0/46.0,-1560.0/46.0)]
		var scales := [60.0/49.0,60.0/46.0]
		for index in range(2):
			var rig = sprites[index].hd_rig
			var idle: Dictionary = rig.sample("idle",0,0)
			var transform: Transform2D = rig.avatar_transform(idle)
			check(transform.origin.is_equal_approx(centers[index]), "Body center matches native C# registration")
			check(is_equal_approx(transform.x.length(),scales[index]) and is_equal_approx(transform.y.length(),scales[index]), "Avatar uniform native scale")
			for facing in [-1,1]:
				var world := Transform2D(0,Vector2(-facing,1),0,Vector2(300,324))
				check((world*transform*Vector2.ZERO).is_equal_approx(Vector2(300-facing*centers[index].x,324+centers[index].y)), "Facing flips avatar around mobile origin")
				var slope := Transform2D(deg_to_rad(30),Vector2(300,300)) * Transform2D(0,Vector2(-facing,1),0,Vector2(0,24))
				check((slope*transform*Vector2.ZERO).is_equal_approx(Vector2(300,300)+(Vector2(-facing*centers[index].x,24+centers[index].y)).rotated(deg_to_rad(30))), "Slope rotates avatar with support")
			for pose in ["moving","charging","recoil","hurt","destroyed"]:
				var state: Dictionary = rig.sample(pose,0.3,0)
				var pose_transform: Transform2D = rig.avatar_transform(state)
				var body := Transform2D(state.body_angle,state.body_offset)
				check(pose_transform.origin.is_equal_approx(body*centers[index]), "Pose follows chassis without hip/body offset")
	check_client_mount()
	await check_dead_rider()
	finish("AVATAR MOUNT CHECKS")

## The client (45b7d6) adds piece hotspot, frame rider point and mobile hotspot,
## nothing else. The expected sum comes from the imported IMG fields.
func check_client_mount() -> void:
	var AvatarArt = load("res://scripts/avatar_art.gd")
	var art = AvatarArt.new()
	var gear: Dictionary = AvatarArt.catalog.defaults(0)
	var sprites: Dictionary = load("res://scripts/game.gd").build_sprites()
	for id in sprites:
		var sprite = sprites[id]
		var points: Array = sprite.meta.get("rider", sprite.sheet("CharacterSpritesheet.png").get("rider", []))
		var adjust: Vector2 = load("res://scripts/mobile_looks.gd").look(id).get("rider_adjust", Vector2.ZERO)
		for pose in ["idle", "moving", "charging", "recoil", "hurt", "unable"]:
			var frame: int = sprite.frame_index(pose, 0.3, 1, false)
			for part in art.sample(gear, 0.0):
				var offset: Array = AvatarArt.catalog.find(gear[str(part.category)]).layers[0].frames[part.frame].offset
				check(sprite.rider_offset(frame) + part.target.position == Vector2(points[frame][0], points[frame][1]) + Vector2(offset[0], offset[1]) + adjust, "Mobile %d %s seats piece %d where the client does" % [id, pose, part.category])

class Recorder extends RefCounted:
	var draws := 0
	func draw(_view, _equipment, _transform, _age, _tint) -> bool:
		draws += 1
		return true

## 4c34aa skips AvataTexture in EPA state 14: the rider points there are garbage.
func check_dead_rider() -> void:
	var Pose = load("res://scripts/sprite_pose.gd")
	var sprites: Dictionary = load("res://scripts/game.gd").build_sprites()
	var drawn := {}
	var view := Node2D.new()
	view.draw.connect(func():
		for id in sprites:
			var sprite = sprites[id]
			sprite.hd_rig.avatars = Recorder.new()
			for pose in ["idle", "destroyed"]:
				sprite.hd_rig.avatars.draws = 0
				sprite.draw(view, Pose.new(Vector2.ZERO, 60.0, 1, {"pose": pose, "frame": sprite.frame_index(pose, 0.0, 0, false), "avatar_context": {"equipment": {"0": "x"}}}))
				drawn["%d %s" % [id, pose]] = sprite.hd_rig.avatars.draws)
	root.add_child(view)
	await process_frame
	await process_frame
	view.free()
	for id in sprites:
		check(drawn.get("%d idle" % id) == 1, "Mobile %d draws its rider while alive" % id)
		check(drawn.get("%d destroyed" % id) == 0, "Mobile %d hides its rider when destroyed" % id)
