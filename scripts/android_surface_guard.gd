extends RefCounted
## Recovers the Android screen after a quick Home and return (ADR-169).
##
## Godot 4.7.2 does not make GLSurfaceView wait for its render thread when the
## surface goes away. If Android destroys and recreates the surface during one
## slow frame, the thread never notices the change: it keeps the dead surface,
## eglSwapBuffers fails with EGL_BAD_SURFACE and no frame is drawn again.
## Queued events still run on that thread, so a stopped frame counter between
## two events proves the state. The guard then repeats the missed callbacks.

const CHECK_MSEC := 500
const RESTORE_MSEC := 100
const HEALTHY_CHECKS := 3
const MAX_REPAIRS := 10

var bridge: RefCounted
var generation := 0
var last_frame := 0
var healthy := 0
var repairs := 0

## Null outside Android, where the runtime plugin does not exist.
static func create() -> RefCounted:
	if not Engine.has_singleton("AndroidRuntime"): return null
	return new(Bridge.new(Engine.get_singleton("AndroidRuntime")))

func _init(value: RefCounted) -> void:
	bridge = value

func start() -> void:
	generation += 1
	healthy = 0
	repairs = 0
	last_frame = bridge.frames()
	bridge.schedule(_check.bind(generation), CHECK_MSEC)

func stop() -> void:
	generation += 1

func _check(id: int) -> void:
	if id != generation: return
	var frame: int = bridge.frames()
	if frame != last_frame:
		last_frame = frame
		healthy += 1
		if healthy < HEALTHY_CHECKS: bridge.schedule(_check.bind(id), CHECK_MSEC)
		return
	healthy = 0
	if repairs >= MAX_REPAIRS:
		print("Android surface: no frames after ", repairs, " repairs")
		return
	repairs += 1
	print("Android surface: frames stopped, repair ", repairs)
	bridge.surface_destroyed()
	# A separate event lets the render thread observe the lost surface first.
	bridge.schedule(_restore.bind(id), RESTORE_MSEC)

func _restore(id: int) -> void:
	# Runs even after another pause: the engine must not lose a live surface.
	bridge.surface_created()
	if id == generation: bridge.schedule(_check.bind(id), CHECK_MSEC)

## Java side. Every guard callback runs on the render thread, like the game.
class Bridge extends RefCounted:
	var runtime: Object
	var view: Object

	func _init(value: Object) -> void:
		runtime = value

	func frames() -> int:
		return Engine.get_process_frames()

	func schedule(action: Callable, msec: int) -> void:
		if view == null: view = find_view(runtime.getActivity().getWindow().getDecorView())
		if view == null: return
		var event: Object = runtime.createRunnableFromGodotCallable(action)
		# The UI thread only forwards the event to the render thread's queue.
		view.postDelayed(runtime.createRunnableFromGodotCallable(_forward.bind(view, event)), msec)

	func _forward(target: Object, event: Object) -> void:
		target.queueEvent(event)

	func surface_destroyed() -> void:
		view.surfaceDestroyed(view.getHolder())

	func surface_created() -> void:
		var holder: Object = view.getHolder()
		if holder.getSurface().isValid(): view.surfaceCreated(holder)

	func find_view(node: Object) -> Object:
		if node.get_java_class().get_java_class_name() == "org.godotengine.godot.GodotGLRenderView": return node
		if not node.has_java_method("getChildCount"): return null
		for index in int(node.getChildCount()):
			var found := find_view(node.getChildAt(index))
			if found != null: return found
		return null
