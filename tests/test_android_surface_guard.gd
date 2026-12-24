extends "res://tests/support/suite.gd"
## Black screen after a quick Home and return: Godot 4.7.2 can miss a surface
## that is replaced during one slow frame and then never draws again.
const PATH := "res://scripts/android_surface_guard.gd"

## Render thread of GLSurfaceView: events run even when frames are blocked.
class FakeBridge extends RefCounted:
	var frame := 0
	var stuck := false
	var recoverable := true
	var surface := true
	var known_surface := true
	var queue: Array = []
	var destroyed := 0
	var created := 0
	func frames() -> int:
		return frame
	func schedule(action: Callable, msec: int) -> void:
		queue.append([action, msec])
	func surface_destroyed() -> void:
		destroyed += 1
		known_surface = false
		if recoverable: stuck = false
	func surface_created() -> void:
		created += 1
		if surface: known_surface = true
	func draw(count: int) -> void:
		if not stuck and known_surface: frame += count
	func run_next(frames_before := 5) -> void:
		draw(frames_before)
		var item: Array = queue.pop_front()
		item[0].call()
	func drain(limit := 60) -> int:
		var steps := 0
		while not queue.is_empty() and steps < limit:
			run_next()
			steps += 1
		return steps

func run() -> void:
	check(ResourceLoader.exists(PATH), "Surface guard exists")
	if ResourceLoader.exists(PATH): scenarios()
	finish("ANDROID SURFACE GUARD CHECKS")

func scenarios() -> void:
	var Guard: Script = load(PATH)
	var bridge := FakeBridge.new()
	var guard = Guard.new(bridge)
	guard.start()
	check(bridge.queue.size() == 1 and bridge.queue[0][1] >= 250, "Return schedules one delayed check")
	check(bridge.drain() < 10 and bridge.destroyed == 0, "Healthy return never touches the surface and stops checking")

	bridge = FakeBridge.new()
	bridge.stuck = true
	guard = Guard.new(bridge)
	guard.start()
	bridge.run_next()
	check(bridge.destroyed == 1 and bridge.created == 0, "Stopped frames report the lost surface first")
	check(bridge.queue.size() == 1, "The new surface is reported in a later event, so the engine sees both")
	bridge.run_next(0)
	check(bridge.created == 1, "The current surface is reported again")
	bridge.drain()
	check(bridge.frame > 0 and bridge.destroyed == 1, "Drawing resumes after one repair")

	bridge = FakeBridge.new()
	guard = Guard.new(bridge)
	guard.start()
	bridge.run_next()
	bridge.stuck = true
	bridge.drain()
	check(bridge.destroyed == 1 and not bridge.stuck, "A swap that fails after the first good check is repaired")

	bridge = FakeBridge.new()
	guard = Guard.new(bridge)
	guard.start()
	bridge.run_next(1)
	check(bridge.destroyed == 0, "One slow frame between checks is not a stopped game")

	bridge = FakeBridge.new()
	bridge.stuck = true
	guard = Guard.new(bridge)
	guard.start()
	guard.stop()
	bridge.drain()
	check(bridge.destroyed == 0, "Leaving again cancels the pending check")
	guard.start()
	bridge.run_next()
	guard.stop()
	bridge.drain()
	check(bridge.created == 1 and bridge.known_surface, "Leaving during a repair still gives the surface back")

	bridge = FakeBridge.new()
	bridge.stuck = true
	bridge.recoverable = false
	guard = Guard.new(bridge)
	guard.start()
	check(bridge.drain(200) < 200 and bridge.destroyed > 1, "Repairs repeat but have a limit")

	var game = load("res://scripts/game.gd").new()
	game.android_test = true
	bridge = FakeBridge.new()
	game.set("surface_guard", Guard.new(bridge))
	game._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(bridge.queue.is_empty(), "Background does not start checks")
	game._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	check(bridge.queue.size() == 1, "Foreground starts the checks")
	game._notification(NOTIFICATION_APPLICATION_RESUMED)
	check(bridge.queue.size() == 1, "The paired resume event does not duplicate them")
	game.free()
