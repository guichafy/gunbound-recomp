extends "res://scripts/menu_screen.gd"
## Room on the local network: the training room with eight seats, teams and
## Ready. It only shows `RoomState` and sends requests through `actions`.
const Tokens = preload("res://scripts/design/tokens.gd")
const RoomState = preload("res://scripts/net/room_state.gd")
const OFFLINE_NODES := ["PlayerSlot", "CpuSlot", "PlayerReady", "CpuReady", "PlayerTeamRank", "RoomMasterKey", "CpuDetail", "RoomSize"]
const READY_FRAME := 3

var seats: Array = []
var title_label: Label
var title_input: LineEdit
var capacity_label: Label
var admin_icon: TextureRect
var size_button: TextureButton
var size_label: Label
var ready_button: TextureButton
var ready_word: Label
var team_button: TextureButton
var start_button: TextureButton
## Controls only the Administrator uses.
var admin_controls: Array[BaseButton] = []
var room = null
var my_id := 0

static func seat_rect(team: int, index: int) -> Rect2:
	return Rect2(Vector2((39 if team == 0 else 497) + (index % 2) * 138, 63 + int(index / 2.0) * 152), Vector2(124, 125))

func build(root: Control, factory, info: Dictionary, callbacks: Dictionary) -> void:
	super.build(root, factory, info, callbacks)
	player_name.visible = false
	weather_caption.visible = false
	show_address(str(info.get("address", "")))

func show_address(address: String) -> void:
	version_tag.text = I18n.text("REDE LOCAL") + "\n" + address
	version_tag.tooltip_text = I18n.text("Endereço do Administrador, para usar em Go To.")
	version_tag.mouse_filter = Control.MOUSE_FILTER_PASS

func build_header(stage: Control, info: Dictionary) -> void:
	super.build_header(stage, info)
	title_label = stage.get_node("RoomTitle")
	title_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	capacity_label = stage.get_node("RoomCapacity")
	owner_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	admin_icon = stage.get_node("RoomRankIcon")
	title_input = LineEdit.new()
	title_input.name = "RoomTitleInput"
	title_input.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title_input.max_length = RoomState.TITLE_LIMIT
	title_input.flat = true
	title_input.position = title_label.position - Vector2(0, 1)
	title_input.tooltip_text = "Título da sala. Enter confirma."
	title_input.add_theme_font_override("font", ui.font)
	title_input.add_theme_font_size_override("font_size", 11)
	for state in ["normal", "focus", "read_only"]:
		title_input.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	title_input.text_submitted.connect(func(_text): title_input.release_focus())
	title_input.focus_exited.connect(func(): actions.request.call("title", title_input.text))
	stage.add_child(title_input)
	title_input.size = Vector2(150, 19)

func build_slots(stage: Control) -> void:
	super.build_slots(stage)
	seats.clear()
	for team in 2:
		for index in RoomState.MAX_SIZE:
			var rect := seat_rect(team, index)
			var tag := "%s%d" % ["A" if team == 0 else "B", index]
			var seat := {"team": team, "anchor": slot_anchor(rect), "strip": stage.get_node("Team" + tag)}
			seat.name = caption(stage, "", rect.position + Vector2(19, 109), Vector2(76, 14), 10, Color("063342"))
			seat.name.name = "SeatName" + tag
			seat.name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			seat.name.mouse_filter = Control.MOUSE_FILTER_PASS
			seat.name.add_theme_constant_override("outline_size", 0)
			seat.rank = texture_rect(stage, "SeatRank" + tag, null, rect.position + Vector2(3, 101), Vector2(10, 17))
			seat.ready = texture_rect(stage, "SeatReady" + tag, room_art.frame("room_status", READY_FRAME), rect.position + Vector2(104, 48), Vector2(19, 40))
			seat.key = texture_rect(stage, "SeatKey" + tag, room_art.frame("room_master_key", 0), rect.position + Vector2(98, 110), Vector2(22, 13))
			seats.append(seat)

func build_centre(stage: Control, weather_label: String) -> void:
	super.build_centre(stage, weather_label)
	for key in OFFLINE_NODES:
		var node = stage.get_node_or_null(key)
		if node != null:
			node.visible = false
	size_button = setting_button("LanRoomSize", Vector2(403,225))
	paint_setting(size_button, "room_size")
	size_button.pressed.connect(func(): actions.request.call("size", room.next_size()))
	size_button.draw.connect(draw_size)
	size_label = caption(size_button, "", Vector2.ZERO, size_button.size, Tokens.size("apoio"), Tokens.color("tinta"), true)
	size_label.add_theme_constant_override("outline_size", 0)
	size_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	size_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	admin_controls.assign([mode_button, stage.get_node("MapPrevious"), map_next])

func draw_size() -> void:
	if not size_label.visible:
		return
	# Stretch a clean column over the baked 1:1 before drawing larger teams.
	var frame := room_art.frame("room_size", setting_frame(size_button))
	var density := frame.get_width() / 81.0
	size_button.draw_texture_rect_region(frame, Rect2(19,0,43,24), Rect2(17*density,0,density,frame.get_height()))

func build_bar(stage: Control) -> void:
	super.build_bar(stage)
	start_button = stage.get_node("Start")
	team_button = chrome.button(stage, "b_ready_changeteam", Vector2(532, 552))
	team_button.name = "ChangeTeam"
	team_button.tooltip_text = "Muda para o outro time, se houver vaga."
	team_button.pressed.connect(func(): actions.request.call("team", 1 - int(room.find(my_id).team)))
	room_buttons.append(team_button)
	ready_button = text_button(stage, "READY", start_button.position)
	ready_button.name = "Ready"
	ready_button.pressed.connect(func(): actions.request.call("ready", not bool(room.find(my_id).ready)))
	room_buttons.append(ready_button)
	ready_word = caption(ready_button, "", Vector2(8, 13), Vector2(91, 19), 13, Color("edf5ff"), true)

## `next` is the RoomState in force; `id` tells which seat is ours.
func show_room(next, id: int) -> void:
	room = next
	my_id = id
	var mine: Dictionary = room.find(id)
	var admin: Dictionary = room.find(RoomState.ADMIN)
	if mine.is_empty() or admin.is_empty():
		return
	var leading := id == RoomState.ADMIN
	for team in 2:
		var pilots: Array = room.team(team)
		for index in RoomState.MAX_SIZE:
			var seat: Dictionary = seats[team * RoomState.MAX_SIZE + index]
			var taken := index < pilots.size()
			seat.strip.visible = index < room.size
			seat.name.text = pilots[index].name if taken else ""
			seat.name.tooltip_text = seat.name.text
			seat.name.mouse_filter = Control.MOUSE_FILTER_PASS if taken else Control.MOUSE_FILTER_IGNORE
			seat.rank.texture = Ranks.icon(pilots[index].rank, false) if taken else null
			seat.key.visible = taken and int(pilots[index].id) == RoomState.ADMIN
			seat.ready.visible = taken and (seat.key.visible or bool(pilots[index].ready))
	title_label.text = room.title
	title_label.visible = not leading
	title_input.visible = leading
	if not title_input.has_focus():
		title_input.text = room.title
	capacity_label.text = "%d/%d" % [room.members.size(), room.size * 2]
	owner_label.text = admin.name
	owner_label.tooltip_text = admin.name
	admin_icon.texture = Ranks.icon(admin.rank, true)
	size_label.text = "%d vs %d" % [room.size, room.size]
	size_label.visible = room.size != 1
	size_button.queue_redraw()
	size_button.tooltip_text = I18n.text("Tamanho da sala: de 1vs1 a 4vs4.")
	show_mode(room.mode)
	refresh_map(room.map)
	start_button.visible = leading
	ready_button.visible = not leading
	ready_word.text = I18n.text("CANCELAR" if mine.ready else "PRONTO")
	status_line.text = status_text(leading, mine)
	refresh_access()

func status_text(leading: bool, mine: Dictionary) -> String:
	if room.playing:
		return I18n.text("Partida em andamento. Espere terminar.")
	if room.can_start():
		return I18n.text("Todos prontos.")
	var missing: int = room.size * 2 - room.members.size()
	if missing > 0:
		return I18n.text("Esperando jogadores: faltam %d.") % missing
	if room.team(0).size() != room.size:
		return I18n.text("Os times precisam ter o mesmo tamanho.")
	if not leading and not mine.ready:
		return I18n.text("Escolha mobile e itens e marque Pronto.")
	return I18n.text("Esperando todos ficarem prontos.")

## Who may press what. Runs again whenever a popup gives the buttons back.
func refresh_access() -> void:
	if room == null or popup_open():
		return
	var locked: bool = my_id != RoomState.ADMIN or room.playing
	for button in admin_controls:
		button.disabled = locked
	size_button.disabled = locked or room.next_size() == room.size
	sync_map_access()
	var mine: Dictionary = room.find(my_id)
	team_button.disabled = mine.is_empty() or room.team(1 - int(mine.team)).size() >= room.size
	start_button.disabled = not room.can_start()
	start_button.tooltip_text = "Começa quando os times estão completos e todos prontos."

func anchors() -> Array:
	var result: Array = []
	for team in 2:
		var pilots: Array = room.team(team) if room != null else []
		for index in mini(pilots.size(), RoomState.MAX_SIZE):
			result.append({"pilot": pilots[index], "at": seats[team * RoomState.MAX_SIZE + index].anchor, "facing": 1 if team == 0 else -1})
	return result

func close_popup() -> void:
	super.close_popup()
	refresh_access()

func refresh_choice() -> void:
	mobile_for = "player"
	refresh_climate()
	mark_grid(RANDOM_CHOICE if player_random else player_vehicle_id)
