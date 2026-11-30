extends Control
## Waiting room of an online match: shows the room code and who has joined.
## The host starts the match.

@onready var _code_label: Label = %CodeLabel
@onready var _copy_button: Button = %CopyButton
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


func _ready() -> void:
	if not OnlineRoom.is_in_room():
		get_tree().change_scene_to_file.call_deferred(Scenes.ONLINE_MENU)
		return
	_notice = OnlineRoom.notice
	OnlineRoom.notice = ""
	_code_label.text = OnlineRoom.room_code
	_start_button.visible = OnlineRoom.is_host
	# Only the host chooses; the others see the choice.
	_target_picker.visible = OnlineRoom.is_host
	_target_picker.value = OnlineRoom.target_score
	_target_picker.value_changed.connect(OnlineRoom.set_target_score)
	OnlineRoom.settings_changed.connect(_refresh)

	_copy_button.pressed.connect(_on_copy_pressed)
	_start_button.pressed.connect(OnlineRoom.start_match)
	_leave_button.pressed.connect(_leave)
	OnlineRoom.players_changed.connect(_on_players_changed)
	OnlineRoom.match_started.connect(_on_match_started)
	OnlineRoom.room_closed.connect(_on_room_closed.unbind(1))

	_player_count = OnlineRoom.players.size()
	_refresh()
	(_start_button if OnlineRoom.is_host else _leave_button).grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_leave()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_leave()


func _on_players_changed() -> void:
	_notice = ""
	if OnlineRoom.players.size() > _player_count:
		Sounds.play(&"join")
	_player_count = OnlineRoom.players.size()
	_refresh()


func _refresh() -> void:
	var players := OnlineRoom.players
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
		status = "Esperando os amigos entrarem…" if not enough else "Todos dentro? Comece a partida!"
	else:
		status = "Esperando o anfitrião começar a partida…"
	_status_label.text = status if _notice.is_empty() else "%s\n%s" % [_notice, status]


func _on_copy_pressed() -> void:
	DisplayServer.clipboard_set(OnlineRoom.room_code)
	_copy_button.text = "Código copiado!"
	get_tree().create_timer(2.0).timeout.connect(func() -> void:
		if is_instance_valid(_copy_button):
			_copy_button.text = "Copiar código")


func _on_match_started() -> void:
	GameSession.start_online()
	get_tree().change_scene_to_file(Scenes.MATCH)


func _on_room_closed() -> void:
	get_tree().change_scene_to_file(Scenes.ONLINE_MENU)


func _leave() -> void:
	OnlineRoom.leave_room()
	get_tree().change_scene_to_file(Scenes.ONLINE_MENU)
