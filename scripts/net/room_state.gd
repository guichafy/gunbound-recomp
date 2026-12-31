extends RefCounted
## Rules of one LAN room (REQ-LAN-3). Only the Administrator's computer runs
## them; the others show the copy they receive. Everything that arrives from the
## network goes through `clean_*` first.
const Items = preload("res://scripts/items.gd")
const Maps = preload("res://scripts/maps.gd")
const Mobiles = preload("res://scripts/mobiles.gd")
const MatchMode = preload("res://scripts/match_mode.gd")
const RoomChoice = preload("res://scripts/room_choice.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Ranks = preload("res://scripts/classic_ranks.gd")

const ADMIN := 1
const MAX_SIZE := 4
const NAME_LIMIT := 20
const TITLE_LIMIT := 28
const RANDOM_MAP := "random"

var title := ""
var map := Maps.DEFAULT
var mode := MatchMode.SOLO
var size := 1
## Join order: {id, name, rank, team, vehicle, items, equipment, attributes, ready}.
var members: Array = []
## A battle is on: nobody enters and nothing changes until it ends.
var playing := false

static func clean_text(value, limit: int, fallback: String) -> String:
	if not value is String:
		return fallback
	var result := ""
	for character in value.left(limit * 2):
		if character.unicode_at(0) >= 32 and character.unicode_at(0) != 127:
			result += character
	result = result.strip_edges().left(limit)
	return fallback if result.is_empty() else result

static func clean_vehicle(value) -> int:
	if value is int and (value == RoomChoice.RANDOM or value in Mobiles.PLAYABLE):
		return value
	return Mobiles.PLAYABLE[0]

static func clean_map(value) -> String:
	return value if value is String and (value == RANDOM_MAP or Maps.is_available(value)) else ""

## Avatar keys by category. Drawing ignores the pieces it does not know.
static func clean_equipment(value) -> Dictionary:
	var result := {}
	if value is Dictionary:
		for category in value:
			if result.size() < 8 and category is String and category.length() <= 4 and value[category] is String and value[category].length() <= 64:
				result[category] = value[category]
	return result

static func clean_member(id: int, pilot) -> Dictionary:
	var source: Dictionary = pilot if pilot is Dictionary else {}
	return {
		"id": id, "name": clean_text(source.get("name"), NAME_LIMIT, "Piloto"), "rank": Ranks.normalize(source.get("rank")),
		"team": 0, "vehicle": clean_vehicle(source.get("vehicle")),
		"items": Items.sanitize(source.get("items") if source.get("items") is Array else []),
		"equipment": clean_equipment(source.get("equipment")),
		"attributes": Attributes.sanitize(source.get("attributes") if source.get("attributes") is Array else []), "ready": false,
	}

func find(id: int) -> Dictionary:
	for member in members:
		if int(member.id) == id:
			return member
	return {}

func team(side: int) -> Array:
	return members.filter(func(member): return int(member.team) == side)

func full() -> bool:
	return members.size() >= size * 2

## New pilots go to the smaller team, A on a tie.
func join(id: int, pilot) -> bool:
	if playing or full() or not find(id).is_empty():
		return false
	var member := clean_member(id, pilot)
	member.team = 0 if team(0).size() <= team(1).size() else 1
	members.append(member)
	return true

func leave(id: int) -> bool:
	var member := find(id)
	members.erase(member)
	return not member.is_empty()

## Smaller sizes need every pilot already placed: nobody is moved or removed.
func fits(value: int) -> bool:
	return value >= 1 and value <= MAX_SIZE and team(0).size() <= value and team(1).size() <= value

func next_size() -> int:
	for step in range(1, MAX_SIZE + 1):
		var value := (size - 1 + step) % MAX_SIZE + 1
		if fits(value):
			return value
	return size

## People only, complete teams (user's choice, 29/12/2026). Start itself is the
## Administrator's Ready.
func can_start() -> bool:
	return not playing and team(0).size() == size and team(1).size() == size \
		and members.all(func(member): return int(member.id) == ADMIN or bool(member.ready))

## Start and end of a battle. Everybody chooses again afterwards.
func set_playing(value: bool) -> void:
	playing = value
	if not playing:
		_clear_ready()

func _clear_ready() -> void:
	for member in members:
		member.ready = false

## One request from `id`. Returns whether the room changed.
func apply(id: int, action) -> bool:
	var member := find(id)
	if playing or member.is_empty() or not action is Array or action.size() != 2 or not action[0] is String:
		return false
	var value = action[1]
	match action[0]:
		"ready":
			if not value is bool or value == member.ready or id == ADMIN:
				return false
			member.ready = value
			return true
		"team":
			if not value is int or value not in [0, 1] or value == member.team or team(value).size() >= size:
				return false
			member.team = value
		"vehicle":
			if clean_vehicle(value) == int(member.vehicle):
				return false
			member.vehicle = clean_vehicle(value)
		"items":
			if not value is Array:
				return false
			member.items = Items.sanitize(value)
		_:
			return id == ADMIN and _administer(action[0], value)
	# A new choice asks for a new Ready.
	member.ready = false
	return true

## The shared choices a guest confirms with Ready.
func rules() -> Array:
	return [map, mode, size]

func _administer(key: String, value) -> bool:
	var previous := rules()
	match key:
		"title":
			title = clean_text(value, TITLE_LIMIT, title)
		"map":
			if clean_map(value).is_empty():
				return false
			map = value
		"mode":
			if not value is String:
				return false
			mode = MatchMode.normalize(value)
		"size":
			if not value is int or not fits(value):
				return false
			size = value
		_:
			return false
	if previous != rules():
		_clear_ready()
	return true

func pack() -> Dictionary:
	return {"title": title, "map": map, "mode": mode, "size": size, "playing": playing, "members": members.duplicate(true)}

## Client copy. False keeps the previous state.
func unpack(data) -> bool:
	if not data is Dictionary or not data.get("members") is Array or not data.get("size") is int:
		return false
	if data.size < 1 or data.size > MAX_SIZE or data.members.size() > MAX_SIZE * 2 or not data.get("mode") is String:
		return false
	var received: Array = []
	for row in data.members:
		if not row is Dictionary or not row.get("id") is int or not row.get("team") is int or row.team not in [0, 1] or not row.get("ready") is bool:
			return false
		var member := clean_member(row.id, row)
		member.team = row.team
		member.ready = row.ready
		received.append(member)
	title = clean_text(data.get("title"), TITLE_LIMIT, title)
	map = clean_map(data.get("map")) if not clean_map(data.get("map")).is_empty() else Maps.DEFAULT
	mode = MatchMode.normalize(data.mode)
	size = data.size
	playing = data.get("playing") == true
	members = received
	return true
