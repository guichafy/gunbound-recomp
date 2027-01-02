extends RefCounted
## PopupGameOptions values that exist in this game (GameClientSettingsInformation).
## Accept saves them next to the profile; progress lives in the profile only.
## The equipped items (PopupSelectItem, REQ-36) are kept here too.

const I18n = preload("res://scripts/i18n.gd")
const Items = preload("res://scripts/items.gd")
const JsonStore = preload("res://scripts/json_store.gd")

var path: String
var language := "en"
var sfx := 100
var bgm := 50
var scroll := 50
# Aiming Mode radio (GameClientSettingsInformation.AimType): 0 Drag, 1 Slice (default).
var aiming := 1
var background := true
# Single switch for every redesigned graphic (ADR-HD-BETA). The original art is the default.
var new_graphics := false
# Readability extras of the battle HUD (ADR-179). Off keeps the client's HUD.
var hud_plus := true
var screen_shake := true
var fullscreen := true
# Last address that answered Go To (REQ-LAN-2).
var lan_address := ""
# Last room choices (ADR-179); empty until the first room is left or started.
var room: Dictionary = {}
# PlayerInformation.SelectedItemTypeList: stable item ids, 6 slots at most.
var items: Array = Items.DEFAULT_LOADOUT.duplicate()
var last_save_ok := true

func _init(save_path: String = "user://profile-options.json") -> void:
	path = save_path

static func valid_address(value) -> bool:
	return value is String and value.is_valid_ip_address() and value.count(".") == 3

func drag_aiming() -> bool:
	return aiming == 0

## 4eeb10/4eeb30 pass(value-100)*100 to DirectSound SetVolume.
## Godot expects linear amplitude: preserve the relative dB curve. Zero also
## disables playback in the native callers; retain a true mute here.
static func volume_gain(value: int) -> float:
	return 0.0 if value<=0 else pow(10.0,(clampi(value,0,100)-100.0)/20.0)

## Camera drag multiplier: 0 → 0.5×, 50 → 1× (current behaviour), 100 → 2×.
func scroll_factor() -> float:
	return pow(2.0, (scroll - 50) / 50.0)

func load_options() -> void:
	var data = JsonStore.read_dict(path)
	if data == null:
		return
	language = I18n.normalize(data.get("language"))
	sfx = JsonStore.read_int(data, "sfx", 0, 100, sfx)
	bgm = JsonStore.read_int(data, "bgm", 0, 100, bgm)
	scroll = JsonStore.read_int(data, "scroll", 0, 100, scroll)
	aiming = JsonStore.read_int(data, "aiming", 0, 1, aiming)
	if data.get("background") is bool:
		background = data.background
	if data.get("new_graphics") is bool:
		new_graphics = data.new_graphics
	for key in ["hud_plus", "screen_shake", "fullscreen"]:
		if data.get(key) is bool:
			set(key, data[key])
	room = data.room if data.get("room") is Dictionary else {}
	lan_address = data.lan_address if valid_address(data.get("lan_address")) else ""
	if data.get("items") is Array:
		items = Items.sanitize(data.items)

func save_options() -> bool:
	last_save_ok = JsonStore.write_atomic(path, {"version": 1, "language": I18n.normalize(language), "sfx": sfx, "bgm": bgm, "scroll": scroll, "aiming": aiming, "background": background, "new_graphics": new_graphics,
		"hud_plus": hud_plus, "screen_shake": screen_shake, "fullscreen": fullscreen, "lan_address": lan_address, "room": room, "items": items})
	return last_save_ok

## Writes only one value, so an open settings window cannot leak its preview.
## An unreadable file is left alone.
func save_value(key: String, value) -> bool:
	set(key, value)
	var data = JsonStore.read_dict(path)
	if data == null:
		if FileAccess.file_exists(path):
			return false
		data = {"version": 1}
	data[key] = value
	return JsonStore.write_atomic(path, data)
