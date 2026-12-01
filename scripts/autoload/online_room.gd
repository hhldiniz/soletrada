extends Node
## Online play: creating or joining a room, the lobby and keeping a match in
## sync between devices.
##
## Devices connect directly to the host with WebRTC (built into browsers; the
## webrtc-native plugin on Android and desktop), with no server involved. To
## connect, the host sends each friend an invite code and the friend sends back
## a reply code (see SignalingCode), e.g. through a chat app.
##
## The host runs the match rules (LocalMatch) and sends the match state to the
## other players after every change; their actions go to the host, which only
## accepts them from the player whose turn it is.

signal players_changed
## Host: the invite for the next friend is ready to be shared.
signal invite_ready(code: String)
## Host: the pending invite didn't work out (reason for the player).
signal invite_failed(reason: String)
## Guest: the reply for the host is ready to be shared.
signal reply_ready(code: String)
signal joined
signal join_failed(reason: String)
signal room_closed(reason: String)
signal match_started
## The host changed the room settings (e.g. target_score).
signal settings_changed
## The match state changed (on every device, including timer updates).
signal state_changed

const MAX_PLAYERS := PlayerNames.MAX_PLAYERS
## Bump when the messages between devices change, so mismatched versions of
## the game don't try to play together.
const PROTOCOL_VERSION := 4
## No STUN/TURN servers: devices find each other with their local addresses,
## so everyone has to be on the same network. Adding a public STUN server here
## (e.g. { "urls": ["stun:stun.l.google.com:19302"] }) would allow some
## connections over the internet, through a third-party service.
const ICE_SERVERS: Array[Dictionary] = []
## Longest wait for a device to list its network addresses before a code is made.
const GATHERING_TIMEOUT := 5.0
## A code is also ready once no new address has shown up for this long. Some
## browsers never report that they finished listing addresses.
const GATHERING_QUIET_TIME := 1.0
## Longest wait for a friend to connect after the host pastes their reply.
const CONNECT_TIMEOUT := 20.0
const NOT_CONNECTED_MESSAGE := "Não foi possível conectar. Confira se vocês estão na mesma rede Wi-Fi e tente com um novo convite."
## How often the host sends the timer to the other players.
const SYNC_INTERVAL := 0.25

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

var _active := false
var _joining := false
var _my_name := ""
## Peer id of each player in the match, by player index (0 once they leave).
var _match_peer_ids: Array[int] = []
var _pending_events: Array = []
var _since_sync := 0.0
var _next_peer_id := 2
## The connection being set up: the host's pending invite or the guest's join.
## { "id", "connection", "sdp", "candidates", "started", "code", "accepted_at" }
var _handshake := {}


func _ready() -> void:
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func _process(delta: float) -> void:
	_update_handshake()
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


## Whether this device can play online (WebRTC is available).
static func is_supported() -> bool:
	return _new_connection() != null


## Creates a room. Returns ERR_UNAVAILABLE if this device can't play online.
func create_room(player_name: String) -> Error:
	leave_room()
	if not is_supported():
		return ERR_UNAVAILABLE
	var peer := WebRTCMultiplayerPeer.new()
	var error := peer.create_server()
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	_active = true
	is_host = true
	players = [{ "id": 1, "name": _clean_name(player_name) }]
	players_changed.emit()
	return OK


## Host: prepares an invite for one more friend. The code comes later through
## invite_ready. A new invite replaces a pending one.
func create_invite() -> Error:
	if not is_host or in_match:
		return ERR_UNAVAILABLE
	if players.size() >= MAX_PLAYERS:
		return ERR_OUT_OF_MEMORY
	_cancel_handshake()
	var connection := _new_connection()
	if connection == null:
		return ERR_UNAVAILABLE
	var id := _next_peer_id
	_next_peer_id += 1
	(multiplayer.multiplayer_peer as WebRTCMultiplayerPeer).add_peer(connection, id)
	_start_handshake(id, connection)
	return connection.create_offer()


## Host: applies a friend's reply to the pending invite. Returns "" or a
## message explaining what's wrong with the code.
func accept_reply(code: String) -> String:
	if not is_host or _handshake.is_empty() or _handshake.code.is_empty():
		return "Crie um convite primeiro."
	if SignalingCode.kind_of(code) == SignalingCode.Kind.INVITE:
		return "Isso é um convite. Cole aqui a resposta que o seu amigo mandou."
	var data := SignalingCode.decode(SignalingCode.Kind.REPLY, code)
	if data.is_empty():
		return "Resposta inválida. Confira se o seu amigo copiou e você colou o texto inteiro."
	if data.id != _handshake.id:
		return "Essa resposta é de outro convite. Peça para o seu amigo usar o convite mais recente."
	var connection: WebRTCPeerConnection = _handshake.connection
	connection.set_remote_description("answer", data.sdp)
	for candidate: Array in data.candidates:
		connection.add_ice_candidate(candidate[0], candidate[1], candidate[2])
	_handshake.accepted_at = Time.get_ticks_msec()
	return ""


## Guest: starts joining the room of an invite. Returns "" or a message
## explaining what's wrong. The reply for the host comes later through
## reply_ready, and the result through joined or join_failed.
func join_with_invite(player_name: String, code: String) -> String:
	leave_room()
	if SignalingCode.kind_of(code) == SignalingCode.Kind.REPLY:
		return "Isso é uma resposta. Cole aqui o convite que o anfitrião mandou."
	var data := SignalingCode.decode(SignalingCode.Kind.INVITE, code)
	if data.is_empty():
		return "Convite inválido. Confira se o anfitrião copiou e você colou o texto inteiro."
	var connection := _new_connection()
	if connection == null:
		return "O modo on-line não está disponível neste aparelho."
	var peer := WebRTCMultiplayerPeer.new()
	peer.create_client(data.id)
	peer.add_peer(connection, 1)
	multiplayer.multiplayer_peer = peer
	_active = true
	_joining = true
	_my_name = _clean_name(player_name)
	_start_handshake(data.id, connection)
	connection.set_remote_description("offer", data.sdp)
	for candidate: Array in data.candidates:
		connection.add_ice_candidate(candidate[0], candidate[1], candidate[2])
	_handshake.accepted_at = Time.get_ticks_msec()
	return ""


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
		if not _handshake.is_empty() and _handshake.id == id:
			_handshake = {}
			invite_failed.emit(reason)
		return
	if not _handshake.is_empty() and _handshake.id == id:
		# The invite worked: the next one starts fresh.
		_handshake = {}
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
	_fail_join(NOT_CONNECTED_MESSAGE)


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


# --- Connection setup ---

static func _new_connection() -> WebRTCPeerConnection:
	var connection := WebRTCPeerConnection.new()
	if connection.initialize({ "iceServers": ICE_SERVERS }) != OK:
		return null
	return connection


func _start_handshake(id: int, connection: WebRTCPeerConnection) -> void:
	_handshake = {
		"id": id,
		"connection": connection,
		"sdp": "",
		"candidates": [],
		"started": Time.get_ticks_msec(),
		"last_candidate_at": 0,
		"code": "",
		"accepted_at": 0,
	}
	# Methods of this node, not lambdas: a lambda capturing the connection would
	# keep it alive forever (the connection holds its signal callbacks), and the
	# WebRTC plugin then waits for it when the game quits.
	connection.session_description_created.connect(_on_session_description_created.bind(id))
	connection.ice_candidate_created.connect(_on_ice_candidate_created.bind(id))


func _on_session_description_created(type: String, sdp: String, id: int) -> void:
	if _handshake.is_empty() or _handshake.id != id:
		return
	_handshake.connection.set_local_description(type, sdp)
	_handshake.sdp = sdp


func _on_ice_candidate_created(media: String, index: int, candidate: String, id: int) -> void:
	if not _handshake.is_empty() and _handshake.id == id:
		_handshake.candidates.append([media, index, candidate])
		_handshake.last_candidate_at = Time.get_ticks_msec()


## Shares the code once the device has listed its network addresses, and
## notices connections that fail.
func _update_handshake() -> void:
	if _handshake.is_empty():
		return
	var connection: WebRTCPeerConnection = _handshake.connection
	if _handshake.code.is_empty() and not _handshake.sdp.is_empty():
		var now := Time.get_ticks_msec()
		var gathered := connection.get_gathering_state() == WebRTCPeerConnection.GATHERING_STATE_COMPLETE
		var quiet: bool = not _handshake.candidates.is_empty() \
			and now - _handshake.last_candidate_at > GATHERING_QUIET_TIME * 1000.0
		var waited: bool = now - _handshake.started > GATHERING_TIMEOUT * 1000.0
		if gathered or quiet or waited:
			var kind := SignalingCode.Kind.INVITE if is_host else SignalingCode.Kind.REPLY
			_handshake.code = SignalingCode.encode(kind, _handshake.id, _handshake.sdp, _handshake.candidates)
			if is_host:
				invite_ready.emit(_handshake.code)
			else:
				reply_ready.emit(_handshake.code)
		return
	var failed := connection.get_connection_state() == WebRTCPeerConnection.STATE_FAILED
	# The guest waits as long as needed for the host to paste the reply.
	var timed_out: bool = is_host and _handshake.accepted_at > 0 \
		and Time.get_ticks_msec() - _handshake.accepted_at > CONNECT_TIMEOUT * 1000.0
	if failed or timed_out:
		if is_host:
			_cancel_handshake()
			invite_failed.emit(NOT_CONNECTED_MESSAGE)
		else:
			_on_connection_failed()


func _cancel_handshake() -> void:
	if _handshake.is_empty():
		return
	if is_host:
		var peer := multiplayer.multiplayer_peer as WebRTCMultiplayerPeer
		if peer != null and peer.has_peer(_handshake.id):
			peer.remove_peer(_handshake.id)
	_handshake.connection.close()
	_handshake = {}


func _reset() -> void:
	_active = false
	_joining = false
	is_host = false
	in_match = false
	target_score = LocalMatch.DEFAULT_TARGET_SCORE
	_next_peer_id = 2
	_handshake = {}
	players.clear()
	current_match = null
	_match_peer_ids.clear()
	_pending_events.clear()


static func _clean_name(player_name: String) -> String:
	var clean := player_name.strip_edges().left(PlayerNames.MAX_NAME_LENGTH)
	return clean if not clean.is_empty() else "Jogador"
