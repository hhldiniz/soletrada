extends Node
## Online play on the local network: creating or joining a room, the lobby and
## keeping a match in sync between devices.
##
## Devices connect directly to the host with ENet (no server involved). The
## host runs the match rules (LocalMatch) and sends the match state to the
## other players after every change; their actions go to the host, which only
## accepts them from the player whose turn it is.

signal players_changed
signal joined
signal join_failed(reason: String)
signal room_closed(reason: String)
signal match_started
## The host changed the room settings (e.g. target_score).
signal settings_changed
## The match state changed (on every device, including timer updates).
signal state_changed

const PORT := 47321
const MAX_PLAYERS := PlayerNames.MAX_PLAYERS
## Bump when the messages between devices change, so mismatched versions of
## the game don't try to play together.
const PROTOCOL_VERSION := 3
const CONNECT_TIMEOUT := 8.0
## How often the host sends the timer to the other players.
const SYNC_INTERVAL := 0.25

var room_code := ""
var is_host := false
## Players in the room, in joining order: [{ "id": peer id, "name": String }].
var players: Array[Dictionary] = []
## Whether a match is being played (false again once it's over).
var in_match := false
## Points needed to win, chosen by the host.
var target_score := LocalMatch.DEFAULT_TARGET_SCORE
## The real match on the host; a mirror updated by the host elsewhere.
var current_match: LocalMatch
## A message for the next screen, e.g. why the room was closed.
var notice := ""
## Address to put in the room code instead of the detected one. For
## development, e.g. "127.0.0.1" to play with two windows on one computer.
var address_override := ""

var _active := false
var _joining := false
var _my_name := ""
## Peer id of each player in the match, by player index (0 once they leave).
var _match_peer_ids: Array[int] = []
var _pending_events: Array = []
var _since_sync := 0.0


func _ready() -> void:
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func _process(delta: float) -> void:
	if not in_match or current_match == null:
		return
	if is_host:
		current_match.advance_time(delta)
		_since_sync += delta
		var running := current_match.state == LocalMatch.State.RUNNING
		if not _pending_events.is_empty() or (running and _since_sync >= SYNC_INTERVAL):
			_send_match_update()
	elif current_match.state == LocalMatch.State.RUNNING:
		# Only for display; the host decides when the time is up.
		current_match.time_left = maxf(current_match.time_left - delta, 0.0)


func is_in_room() -> bool:
	return _active and not _joining


## Creates a room. Returns ERR_CANT_RESOLVE when not on a local network.
func create_room(player_name: String) -> Error:
	leave_room()
	var address := address_override if not address_override.is_empty() else RoomCode.find_local_address()
	if address.is_empty():
		return ERR_CANT_RESOLVE
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(PORT, MAX_PLAYERS - 1)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	_active = true
	is_host = true
	room_code = RoomCode.encode(address)
	players = [{ "id": 1, "name": _clean_name(player_name) }]
	players_changed.emit()
	return OK


## Starts joining the room with the given code. The result comes later
## through joined or join_failed.
func join_room(player_name: String, code: String) -> Error:
	leave_room()
	var address := RoomCode.decode(code)
	if address.is_empty():
		return ERR_INVALID_DATA
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address, PORT)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	_active = true
	_joining = true
	is_host = false
	room_code = RoomCode.format(code)
	_my_name = _clean_name(player_name)
	get_tree().create_timer(CONNECT_TIMEOUT).timeout.connect(_on_connect_timeout.bind(peer))
	return OK


## Leaves the room. When the host leaves, the room closes for everyone.
func leave_room() -> void:
	if _active:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	_reset()


func set_target_score(points: int) -> void:
	if not is_host or in_match:
		return
	target_score = points
	for player in _remote_players():
		_receive_settings.rpc_id(player.id, target_score)
	settings_changed.emit()


func my_player_index() -> int:
	return _match_peer_ids.find(multiplayer.get_unique_id())


func start_match() -> void:
	if not is_host or in_match or players.size() < 2:
		return
	var names: Array[String] = []
	_match_peer_ids.clear()
	for player in players:
		names.append(player.name)
		_match_peer_ids.append(player.id)
	current_match = LocalMatch.new(names, target_score)
	# Collect what happens so the other players can replay it (see _receive_match_update).
	for signal_name in ["turn_ready", "turn_started", "letter_selected", "answer_confirmed", "player_eliminated", "player_left", "round_over"]:
		current_match.connect(signal_name, _queue_match_event_with_arg.bind(signal_name))
	current_match.letters_refilled.connect(_queue_match_event.bind("letters_refilled"))
	current_match.match_over.connect(_queue_match_event.bind("match_over"))
	in_match = true
	current_match.start_round()
	_pending_events.clear()
	for player in _remote_players():
		_receive_match_start.rpc_id(player.id, current_match.to_snapshot(), _match_peer_ids)
	match_started.emit()


func start_next_round() -> void:
	if is_host and in_match and current_match.state == LocalMatch.State.ROUND_OVER:
		current_match.start_round()
		_send_match_update()


## Ends the match for everyone before anyone reaches the target score;
## whoever has the most points wins.
func end_match_early() -> void:
	if not is_host or not in_match:
		return
	current_match.end_match()
	_send_match_update()


func request_start_turn() -> void:
	_request_action.rpc_id(1, "start_turn", "")


func request_select_letter(letter: String) -> void:
	_request_action.rpc_id(1, "select_letter", letter)


func request_confirm_answer() -> void:
	_request_action.rpc_id(1, "confirm_answer", "")


# --- Host side ---

@rpc("any_peer", "reliable")
func _request_join(player_name: String, protocol_version: int) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	var clean_name := _clean_name(player_name)
	var reason := ""
	if protocol_version != PROTOCOL_VERSION:
		reason = "Vocês estão com versões diferentes do jogo."
	elif in_match:
		reason = "A partida já começou."
	elif players.size() >= MAX_PLAYERS:
		reason = "A sala está cheia."
	elif players.any(func(p: Dictionary) -> bool: return p.name.to_lower() == clean_name.to_lower()):
		reason = "Já tem alguém chamado %s na sala. Escolha outro nome." % clean_name
	if not reason.is_empty():
		_receive_join_rejection.rpc_id(id, reason)
		return
	players.append({ "id": id, "name": clean_name })
	_receive_settings.rpc_id(id, target_score)
	_receive_join_acceptance.rpc_id(id)
	_send_players()


@rpc("any_peer", "call_local", "reliable")
func _request_action(action: String, letter: String) -> void:
	if not is_host or not in_match:
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = multiplayer.get_unique_id()
	if _match_peer_ids.find(sender) != current_match.current_player:
		return
	match action:
		"start_turn":
			current_match.start_turn()
		"select_letter":
			current_match.select_letter(letter)
		"confirm_answer":
			current_match.confirm_answer()
	_send_match_update()


func _on_peer_disconnected(id: int) -> void:
	if not is_host:
		return
	var index := players.find_custom(func(p: Dictionary) -> bool: return p.id == id)
	if index < 0:
		return
	players.remove_at(index)
	_send_players()
	if not in_match:
		return
	var player_index := _match_peer_ids.find(id)
	if player_index >= 0:
		_match_peer_ids[player_index] = 0
		current_match.forfeit(player_index)
	if current_match.state != LocalMatch.State.MATCH_OVER and current_match.remaining_player_count() < 2:
		current_match.end_match()
	_send_match_update()


func _send_players() -> void:
	for player in _remote_players():
		_receive_players.rpc_id(player.id, players)
	players_changed.emit()


func _queue_match_event(signal_name: String) -> void:
	_pending_events.append([signal_name])


func _queue_match_event_with_arg(arg: Variant, signal_name: String) -> void:
	_pending_events.append([signal_name, arg])


func _send_match_update() -> void:
	var snapshot := current_match.to_snapshot()
	for player in _remote_players():
		_receive_match_update.rpc_id(player.id, snapshot, _pending_events)
	_pending_events.clear()
	_since_sync = 0.0
	if current_match.state == LocalMatch.State.MATCH_OVER:
		in_match = false
	state_changed.emit()


func _remote_players() -> Array[Dictionary]:
	return players.filter(func(p: Dictionary) -> bool: return p.id != multiplayer.get_unique_id())


# --- Other players' side ---

func _on_connected_to_server() -> void:
	_request_join.rpc_id(1, _my_name, PROTOCOL_VERSION)


func _on_connection_failed() -> void:
	_fail_join("Não foi possível entrar na sala. Confira o código e se vocês estão na mesma rede Wi-Fi.")


func _on_connect_timeout(peer: ENetMultiplayerPeer) -> void:
	if _joining and multiplayer.multiplayer_peer == peer:
		_on_connection_failed()


func _on_server_disconnected() -> void:
	var reason := "O anfitrião fechou a sala."
	leave_room()
	notice = reason
	room_closed.emit(reason)


@rpc("authority", "reliable")
func _receive_join_rejection(reason: String) -> void:
	_fail_join(reason)


@rpc("authority", "reliable")
func _receive_join_acceptance() -> void:
	_joining = false
	joined.emit()


@rpc("authority", "reliable")
func _receive_settings(points_to_win: int) -> void:
	target_score = points_to_win
	settings_changed.emit()


@rpc("authority", "reliable")
func _receive_players(room_players: Array) -> void:
	players.assign(room_players)
	players_changed.emit()


@rpc("authority", "reliable")
func _receive_match_start(snapshot: Dictionary, match_peer_ids: Array) -> void:
	current_match = LocalMatch.new(Array(snapshot.players, TYPE_STRING, &"", null))
	current_match.apply_snapshot(snapshot)
	_match_peer_ids.assign(match_peer_ids)
	in_match = true
	match_started.emit()


@rpc("authority", "reliable")
func _receive_match_update(snapshot: Dictionary, events: Array) -> void:
	if current_match == null:
		return
	current_match.apply_snapshot(snapshot)
	# Replay what happened so screens can react to it like on the host.
	if current_match.state == LocalMatch.State.MATCH_OVER:
		in_match = false
	for event: Array in events:
		current_match.emit_signal.callv(event)
	state_changed.emit()


func _fail_join(reason: String) -> void:
	leave_room()
	join_failed.emit(reason)


func _reset() -> void:
	_active = false
	_joining = false
	is_host = false
	in_match = false
	target_score = LocalMatch.DEFAULT_TARGET_SCORE
	room_code = ""
	players.clear()
	current_match = null
	_match_peer_ids.clear()
	_pending_events.clear()


static func _clean_name(player_name: String) -> String:
	var clean := player_name.strip_edges().left(PlayerNames.MAX_NAME_LENGTH)
	return clean if not clean.is_empty() else "Jogador"
