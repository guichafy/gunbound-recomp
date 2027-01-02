extends RefCounted
## Local-network rooms in the scene: search in the lobby, dialogs and the room
## screen. Rules and sockets live in `scripts/net`; Game only forwards its events.
const I18n = preload("res://scripts/i18n.gd")
const Browser = preload("res://scripts/net/lan_browser.gd")
const LanRoom = preload("res://scripts/net/lan_room.gd")
const LanMatch = preload("res://scripts/net/lan_match.gd")
const RoomState = preload("res://scripts/net/room_state.gd")
const RoomScreen = preload("res://scripts/lan_room_screen.gd")
const DIRECT_LIMIT := 4.0
const REASONS := {
	"admin_left": "O Administrador saiu e a sala foi fechada.",
	"unreachable": "O computador da sala não respondeu.\nConfira o firewall e se os dois estão na mesma rede.",
	"full": "A sala está cheia.",
	"version": "A sala usa outra versão do jogo.\nTodos precisam da mesma versão.",
	"playing": "A partida dessa sala já começou.",
	"closed": "A sala foi fechada.",
	"sync": "Não foi possível sincronizar a partida.",
	"port": "Não foi possível abrir a sala neste computador.",
	"search": "Nenhuma sala respondeu nesse endereço.",
	"address": "Digite um endereço como 192.168.0.10.",
}

var game
var browser = null
var room = null
## The match being loaded or played: what the Administrator sent, and its steps.
var plan := {}
var battle = null
var direct := ""
var direct_wait := 0.0
var _startable := false
var _gone: Array = []
var _early: Array = []

func _init(host) -> void:
	game = weakref(host)

func available() -> bool:
	return not game.get_ref().android_enabled()

func in_room() -> bool:
	return room != null and room.joined

func poll(delta: float) -> void:
	# Closing the message, by button or Esc, gives up the attempt behind it.
	if not game.get_ref().overlays.is_open():
		direct = ""
		if room != null and not room.joined:
			leave_room()
	if room != null:
		room.poll(delta)
	if battle != null and battle.sync_failed:
		game.get_ref().show_lobby()
		show_reason("sync")
		return
	if battle != null:
		_show_waiting("WaitingPilots", "Esperando os outros jogadores carregarem…", not battle.running)
		_show_waiting("WaitingReturn", "Aguardando confirmação do retorno…", battle.return_pending())
	if browser != null:
		browser.poll(delta)
		if not direct.is_empty():
			_follow_direct(delta)

func stop_search() -> void:
	if browser != null:
		browser.stop()
	browser = null
	direct = ""

func leave_room() -> void:
	if room != null:
		room.close()
	room = null
	battle = null
	plan = {}

func stop() -> void:
	stop_search()
	leave_room()

## Lobby on screen: look for rooms.
func enter_lobby() -> void:
	stop()
	if not available():
		return
	browser = Browser.new()
	if not browser.start(game.get_ref().version()):
		browser = null
		return
	browser.changed.connect(refresh_rooms)
	refresh_rooms()

func refresh_rooms() -> void:
	var host = game.get_ref()
	if browser != null and host.lobby != null:
		host.lobby.show_rooms(browser.rooms.values(), browser.listed(host.lobby.room_filter == "waiting"))

# ---------------------------------------------------------------- dialogs

func _dialog(title: String, text: String) -> Panel:
	var host = game.get_ref()
	host.overlays.message(host, "lan", title, text)
	return host.overlays.message_card

func show_reason(reason: String) -> void:
	var host = game.get_ref()
	host.ui.button(_dialog("Sala em rede", REASONS[reason]), "OK", Vector2(32, 148), Vector2(456, 46), host.close_overlay, true)

func show_create() -> void:
	var host = game.get_ref()
	if not available():
		host.show_menu()
		return
	var card := _dialog("Criar sala", "O sistema pode pedir acesso à rede local. Permita\npara os outros jogadores verem a sala.")
	var network: Button = host.ui.button(card, "SALA EM REDE", Vector2(32, 148), Vector2(222, 46), create, true)
	network.name = "CreateLan"
	var training: Button = host.ui.button(card, "TREINO CONTRA CPU", Vector2(266, 148), Vector2(222, 46), host.show_menu)
	training.name = "CreateTraining"
	host.ui.button(card, "CANCELAR", Vector2(376, 24), Vector2(112, 34), host.close_overlay)

func show_address() -> void:
	var host = game.get_ref()
	var card := _dialog("Ir para uma sala", "Digite o endereço mostrado na sala.")
	var field := LineEdit.new()
	field.name = "LanAddress"
	field.placeholder_text = "192.168.0.10"
	field.max_length = 15
	field.text = host.options.lan_address
	field.position = Vector2(32, 116)
	card.add_child(field)
	field.size = Vector2(456, 38)
	field.text_submitted.connect(go_to)
	field.grab_focus()
	field.select_all()
	host.ui.button(card, "ENTRAR", Vector2(32, 164), Vector2(222, 46), func(): go_to(field.text), true)
	host.ui.button(card, "CANCELAR", Vector2(266, 164), Vector2(222, 46), host.close_overlay)

# ---------------------------------------------------------------- actions

func pilot() -> Dictionary:
	var host = game.get_ref()
	return {"name": host.profile.nickname, "rank": host.profile.rank, "vehicle": host.RoomChoice.RANDOM if host.player_random else host.vehicle,
		"items": host.options.items.duplicate(), "equipment": host.profile.equipped_set(), "attributes": host.profile.attributes.duplicate()}

func create() -> void:
	var host = game.get_ref()
	var next := LanRoom.new()
	var title: String = I18n.text("Sala de %s") % host.profile.nickname
	if next.host(pilot(), title, {"size": 1, "map": host.room_map_id, "mode": host.room_mode}, host.version()) != OK:
		show_reason("port")
		return
	_open(next)
	show_room()

func join(found: Dictionary) -> void:
	if room != null or found.is_empty():
		return
	if not found.compatible:
		show_reason("version")
		return
	if not found.open:
		show_reason("playing")
		return
	if found.players >= found.size * 2:
		show_reason("full")
		return
	var host = game.get_ref()
	var next := LanRoom.new()
	if next.join(found.address, found.port, pilot(), host.version()) != OK:
		show_reason("unreachable")
		return
	_open(next)
	host.ui.button(_dialog("Sala em rede", "Entrando na sala…"), "CANCELAR", Vector2(32, 148), Vector2(456, 46), host.close_overlay)

func go_to(text: String) -> void:
	var address := text.strip_edges()
	if browser == null or not game.get_ref().options.valid_address(address):
		show_reason("address")
		return
	direct = address
	direct_wait = DIRECT_LIMIT
	browser.seek(address)
	var host = game.get_ref()
	host.ui.button(_dialog("Sala em rede", "Procurando a sala…"), "CANCELAR", Vector2(32, 148), Vector2(456, 46), host.close_overlay)

func _follow_direct(delta: float) -> void:
	direct_wait -= delta
	# One computer may hold two rooms: give the one that fits time to answer.
	var found: Dictionary = browser.at(direct, direct_wait < DIRECT_LIMIT - 1.5)
	if not found.is_empty():
		var options = game.get_ref().options
		if options.lan_address != direct:
			options.save_value("lan_address", direct)
		direct = ""
		join(found)
	elif direct_wait <= 0.0:
		direct = ""
		show_reason("search")

func _open(next) -> void:
	room = next
	_startable = false
	room.changed.connect(_on_room_changed)
	room.closed.connect(_on_room_closed)
	room.started.connect(_on_started)
	room.battle.connect(func(from, data):
		if battle != null:
			battle.receive(from, data)
		elif not plan.is_empty():
			# Another computer loaded faster than this one.
			_early.append([from, data]))
	room.left.connect(func(id):
		if battle != null:
			battle.leave(id)
		elif not plan.is_empty():
			_gone.append(id))

func _on_room_changed() -> void:
	var host = game.get_ref()
	if not in_room():
		return
	var startable: bool = room.admin and room.state.can_start()
	if startable and not _startable:
		host.call_attention()
	_startable = startable
	if not plan.is_empty():
		return
	if host.menu is RoomScreen:
		host.menu.show_room(room.state, room.my_id())
	else:
		show_room()

func _on_room_closed(reason: String) -> void:
	room = null
	var host = game.get_ref()
	# A finished match keeps its result on screen; OK then returns to the lobby.
	if battle != null and battle.finished():
		return
	if host.menu is RoomScreen or battle != null:
		host.show_lobby()
	show_reason(reason)

func request(key: String, value) -> void:
	if in_room():
		room.request(key, value)

func show_room() -> void:
	stop_search()
	var host = game.get_ref()
	host.show_menu(RoomScreen.new(), {
		"select_map": func(id): request("map", id),
		"select_vehicle": func(id):
			host.select_vehicle(id)
			request("vehicle", host.RoomChoice.RANDOM if host.player_random else host.vehicle),
		"set_mode": func(value): request("mode", value),
		"commit_items": func(next):
			host.commit_items(next)
			request("items", host.options.items.duplicate()),
		"start": start, "request": request,
	}, {"map_id": room.state.map, "mode": room.state.mode, "address": address()})
	host.menu.show_room(room.state, room.my_id())

# ----------------------------------------------------------------- battle

func start() -> void:
	var host = game.get_ref()
	if not in_room() or not room.admin or not room.state.can_start():
		return
	var next := LanMatch.plan(room.state, host.room_rng, host.profile.catalog.bonuses)
	if next.is_empty():
		host.menu.status_line.text = I18n.text("Recursos do mapa indisponíveis")
		return
	room.start(next)

func _on_started(next: Dictionary) -> void:
	var host = game.get_ref()
	var config := LanMatch.resolve(next)
	if config.is_empty() or not next.pilots.any(func(pilot): return pilot.id == room.my_id()):
		host.show_lobby()
		show_reason("sync")
		return
	plan = next
	_gone.clear()
	_early.clear()
	if host.menu.popup_open():
		host.menu.cancel_popup()
	host.open_loading(config)
	host.call_attention()

func my_seat() -> int:
	return 0 if plan.is_empty() else maxi(0, _ids().find(room.my_id()))

func _ids() -> Array:
	return plan.pilots.map(func(pilot): return int(pilot.id))

## The match is built here. It runs when every computer says the same.
func begin_battle() -> void:
	battle = LanMatch.new(game.get_ref().model, _ids(), room.my_id(), room.admin)
	battle.send.connect(func(data):
		if room != null:
			room.send_all(data))
	battle.send_to.connect(func(id, data):
		if room != null:
			room.send_to(id, data))
	for id in _gone:
		battle.leave(id)
	for message in _early:
		battle.receive(message[0], message[1])
	_early.clear()
	battle.ready()

func actions():
	return LanMatch.Actions.new(battle)

func names() -> Array:
	return [] if battle == null else plan.pilots.map(func(pilot): return str(pilot.name))

func ranks() -> Array:
	return [] if battle == null else plan.pilots.map(func(pilot): return int(pilot.rank))

func match_finished() -> void:
	if battle != null and room != null:
		room.finish()

func leave_result() -> void:
	battle = null
	plan = {}
	if in_room():
		show_room()
	else:
		game.get_ref().show_lobby()

func _show_waiting(key: String, text: String, waiting: bool) -> void:
	var host = game.get_ref()
	var notice = host.root.get_node_or_null(key)
	if not waiting and notice != null:
		notice.name = "Old" + key
		notice.queue_free()
	elif waiting and notice == null and host.screen == "match":
		host.network_notice(key, text, 200.0)

func address() -> String:
	if not room.admin:
		return ""
	var addresses := Browser.local_addresses()
	return "\n".join(addresses.slice(0, 2))

func vehicles() -> Array:
	return room.state.members.map(func(member): return int(member.vehicle))
