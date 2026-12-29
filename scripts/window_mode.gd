extends RefCounted
## Desktop window mode (ADR-179). The phone always owns the whole screen, and
## a headless run has no window to change.

const RATIO := 1280.0 / 800.0
# Share of the usable screen taken by the first window.
const WINDOW_SHARE := 0.8

static func supported() -> bool:
	return not OS.has_feature("android") and DisplayServer.get_name() != "headless"

static func is_fullscreen(window: Window) -> bool:
	return window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]

## 16:10 window centred on the usable area, title bar included in the slack.
static func window_rect(area: Rect2i) -> Rect2i:
	var width := minf(area.size.x * WINDOW_SHARE, area.size.y * WINDOW_SHARE * RATIO)
	var extent := Vector2i((Vector2(width, width / RATIO)).round())
	return Rect2i(area.position + (area.size - extent) / 2, extent)

static func apply(window: Window, fullscreen: bool) -> void:
	if not supported():
		return
	if fullscreen:
		if not is_fullscreen(window):
			window.mode = Window.MODE_FULLSCREEN
		return
	window.mode = Window.MODE_WINDOWED
	var area := DisplayServer.screen_get_usable_rect(window.current_screen)
	if area.has_area():
		var rect := window_rect(area)
		window.size = rect.size
		window.position = rect.position
