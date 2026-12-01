extends Control
## Waiting room of an online match: the host invites friends (one invite and
## reply per friend) and starts the match; everyone sees who has joined.

@onready var _invite_section: Control = %InviteSection
@onready var _invite_button: Button = %InviteButton
@onready var _invite_box: Control = %InviteBox
@onready var _invite_field: LineEdit = %InviteField
@onready var _copy_invite_button: Button = %CopyInviteButton
@onready var _share_invite_button: Button = %ShareInviteButton
@onready var _reply_field: LineEdit = %ReplyField
@onready var _paste_reply_button: Button = %PasteReplyButton
@onready var _connect_button: Button = %ConnectButton
@onready var _invite_status: Label = %InviteStatus
@onready var _target_label: Label = %TargetLabel
@onready var _target_picker: TargetScorePicker = %TargetPicker
@onready var _players_header: Label = %PlayersHeader
@onready var _player_list: VBoxContainer = %PlayerList
@onready var _status_label: Label = %StatusLabel
@onready var _start_button: Button = %StartButton
@onready var _leave_button: Button = %LeaveButton

## Shown until the player list changes, e.g. why the last match ended.
var _notice := ""
var _player_count := 0
var _clipboard := ClipboardReader.new()


func _ready() -> void:
	if not OnlineRoom.is_in_room():
		get_tree().change_scene_to_file.call_deferred(Scenes.ONLINE_MENU)
		return
	_notice = OnlineRoom.notice
	OnlineRoom.notice = ""
	_start_button.visible = OnlineRoom.is_host
	_invite_section.visible = OnlineRoom.is_host
	# Only the host chooses; the others see the choice.
	_target_picker.visible = OnlineRoom.is_host
	_target_picker.value = OnlineRoom.target_score

	_invite_button.pressed.connect(_on_invite_pressed)
	_copy_invite_button.pressed.connect(_on_copy_invite_pressed)
	_share_invite_button.pressed.connect(func() -> void:
		Share.share_text(Share.invite_message(_invite_field.text), "Convite para o Soletrada"))
	_paste_reply_button.pressed.connect(_on_paste_reply_pressed)
	_reply_field.text_changed.connect(_on_reply_changed.unbind(1))
	_reply_field.text_submitted.connect(_on_connect_pressed.unbind(1))
	_connect_button.pressed.connect(_on_connect_pressed)
	_target_picker.value_changed.connect(OnlineRoom.set_target_score)
	_start_button.pressed.connect(OnlineRoom.start_match)
	_leave_button.pressed.connect(_leave)
	OnlineRoom.invite_ready.connect(_on_invite_ready)
	OnlineRoom.invite_failed.connect(_on_invite_failed)
	OnlineRoom.settings_changed.connect(_refresh)
	OnlineRoom.players_changed.connect(_on_players_changed)
	OnlineRoom.match_started.connect(_on_match_started)
	OnlineRoom.room_closed.connect(_on_room_closed.unbind(1))

	_player_count = OnlineRoom.players.size()
	_reset_invite("Convidar jogador")
	_refresh()
	(_invite_button if OnlineRoom.is_host else _leave_button).grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_leave()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_leave()


# --- Invites (host) ---

func _on_invite_pressed() -> void:
	var error := OnlineRoom.create_invite()
	if error == ERR_OUT_OF_MEMORY:
		_show_invite_status("A sala está cheia.", true)
		return
	if error != OK:
		_show_invite_status("Não foi possível criar o convite (%s)." % error_string(error), true)
		return
	_invite_box.hide()
	_invite_button.disabled = true
	_invite_button.text = "Preparando o convite…"
	_show_invite_status("")


func _on_invite_ready(code: String) -> void:
	_invite_field.text = code
	_reply_field.text = ""
	_invite_box.show()
	_invite_button.disabled = false
	_invite_button.text = "Gerar outro convite"
	_connect_button.disabled = true
	_show_invite_status("")
	_share_invite_button.grab_focus()


func _on_invite_failed(reason: String) -> void:
	_reset_invite("Convidar jogador")
	_show_invite_status(reason, true)


func _on_copy_invite_pressed() -> void:
	DisplayServer.clipboard_set(_invite_field.text)
	_copy_invite_button.text = "Copiado!"
	get_tree().create_timer(2.0).timeout.connect(func() -> void:
		if is_instance_valid(_copy_invite_button):
			_copy_invite_button.text = "Copiar")


func _on_paste_reply_pressed() -> void:
	_clipboard.read(func(text: String) -> void:
		if not is_inside_tree():
			return
		if text.strip_edges().is_empty():
			_show_invite_status("Não deu para ler a área de transferência. Toque no campo e cole a resposta.", true)
			return
		_reply_field.text = text.strip_edges()
		_on_reply_changed())


func _on_reply_changed() -> void:
	_connect_button.disabled = _reply_field.text.strip_edges().is_empty()
	_show_invite_status("")


func _on_connect_pressed() -> void:
	if _connect_button.disabled:
		return
	var problem := OnlineRoom.accept_reply(_reply_field.text)
	if not problem.is_empty():
		_show_invite_status(problem, true)
		return
	_connect_button.disabled = true
	_show_invite_status("Conectando…")


func _reset_invite(button_text: String) -> void:
	_invite_box.hide()
	_invite_field.text = ""
	_reply_field.text = ""
	_invite_button.disabled = false
	_invite_button.text = button_text


func _show_invite_status(text: String, is_error := false) -> void:
	_invite_status.theme_type_variation = &"ErrorLabel" if is_error else &"SubtitleLabel"
	_invite_status.text = text


# --- Room ---

func _on_players_changed() -> void:
	_notice = ""
	var players := OnlineRoom.players
	if players.size() > _player_count:
		Sounds.play(&"join")
		if OnlineRoom.is_host:
			_reset_invite("Convidar outro jogador")
			_show_invite_status("%s entrou na sala!" % players[players.size() - 1].name)
	_player_count = players.size()
	_refresh()


func _refresh() -> void:
	var players := OnlineRoom.players
	_invite_button.visible = players.size() < OnlineRoom.MAX_PLAYERS
	if OnlineRoom.is_host:
		_target_label.text = "Pontos para vencer"
	else:
		_target_label.text = "Pontos para vencer: %d" % OnlineRoom.target_score
	_players_header.text = "Jogadores (%d/%d)" % [players.size(), OnlineRoom.MAX_PLAYERS]
	for row in _player_list.get_children():
		_player_list.remove_child(row)
		row.queue_free()
	for i in players.size():
		var row := Label.new()
		var tags := PackedStringArray()
		if i == 0:
			tags.append("anfitrião")
		if players[i].id == multiplayer.get_unique_id():
			tags.append("você")
		row.text = players[i].name if tags.is_empty() else "%s (%s)" % [players[i].name, ", ".join(tags)]
		row.theme_type_variation = &"PlayerChipCurrent" if players[i].id == multiplayer.get_unique_id() else &"PlayerChip"
		_player_list.add_child(row)

	var enough := players.size() >= 2
	_start_button.disabled = not enough
	var status := ""
	if OnlineRoom.is_host:
		status = "Convide os amigos para começar." if not enough else "Todos dentro? Comece a partida!"
	else:
		status = "Esperando o anfitrião começar a partida…"
	_status_label.text = status if _notice.is_empty() else "%s\n%s" % [_notice, status]


func _on_match_started() -> void:
	GameSession.start_online()
	get_tree().change_scene_to_file(Scenes.MATCH)


func _on_room_closed() -> void:
	get_tree().change_scene_to_file(Scenes.ONLINE_MENU)


func _leave() -> void:
	OnlineRoom.leave_room()
	get_tree().change_scene_to_file(Scenes.ONLINE_MENU)
