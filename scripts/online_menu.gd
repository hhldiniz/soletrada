extends Control
## Online play: create a room or join a friend's room with its code.

@onready var _name_field: LineEdit = %NameField
@onready var _create_button: Button = %CreateButton
@onready var _code_field: LineEdit = %CodeField
@onready var _join_button: Button = %JoinButton
@onready var _status_label: Label = %StatusLabel
@onready var _back_button: Button = %BackButton

var _connecting := false


func _ready() -> void:
	_name_field.max_length = PlayerNames.MAX_NAME_LENGTH
	_name_field.text = GameSettings.player_name
	_status_label.text = OnlineRoom.notice
	OnlineRoom.notice = ""

	_name_field.text_changed.connect(_on_input_changed.unbind(1))
	_code_field.text_changed.connect(_on_code_changed)
	_code_field.text_submitted.connect(_on_join_pressed.unbind(1))
	_create_button.pressed.connect(_on_create_pressed)
	_join_button.pressed.connect(_on_join_pressed)
	_back_button.pressed.connect(_go_back)
	OnlineRoom.joined.connect(_on_joined)
	OnlineRoom.join_failed.connect(_on_join_failed)

	_update_buttons()
	if _name_field.text.is_empty():
		_name_field.grab_focus()
	else:
		_create_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_go_back()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()


func _on_input_changed() -> void:
	_status_label.text = ""
	_update_buttons()


## Keeps the code in capitals as it is typed.
func _on_code_changed(new_text: String) -> void:
	var upper := new_text.to_upper()
	if upper != new_text:
		var caret := _code_field.caret_column
		_code_field.text = upper
		_code_field.caret_column = caret
	_on_input_changed()


func _update_buttons() -> void:
	var has_name := not _name_field.text.strip_edges().is_empty()
	var has_code := RoomCode.normalize(_code_field.text).length() == RoomCode.LENGTH
	_create_button.disabled = _connecting or not has_name
	_join_button.disabled = _connecting or not has_name or not has_code
	_name_field.editable = not _connecting
	_code_field.editable = not _connecting


func _on_create_pressed() -> void:
	_remember_name()
	var error := OnlineRoom.create_room(_name_field.text)
	match error:
		OK:
			get_tree().change_scene_to_file(Scenes.ONLINE_LOBBY)
		ERR_CANT_RESOLVE:
			_status_label.text = "Conecte-se a uma rede Wi-Fi para criar uma sala."
		_:
			_status_label.text = "Não foi possível criar a sala (%s)." % error_string(error)


func _on_join_pressed() -> void:
	if _join_button.disabled:
		return
	if not RoomCode.is_valid(_code_field.text):
		_status_label.text = "Código inválido. Confira e tente de novo."
		return
	_remember_name()
	var error := OnlineRoom.join_room(_name_field.text, _code_field.text)
	if error != OK:
		_status_label.text = "Não foi possível entrar na sala (%s)." % error_string(error)
		return
	_connecting = true
	_status_label.theme_type_variation = &"SubtitleLabel"
	_status_label.text = "Entrando na sala…"
	_update_buttons()


func _on_joined() -> void:
	get_tree().change_scene_to_file(Scenes.ONLINE_LOBBY)


func _on_join_failed(reason: String) -> void:
	_connecting = false
	_status_label.theme_type_variation = &"ErrorLabel"
	_status_label.text = reason
	_update_buttons()


func _remember_name() -> void:
	GameSettings.player_name = _name_field.text.strip_edges()
	GameSettings.save_settings()


func _go_back() -> void:
	OnlineRoom.leave_room()
	get_tree().change_scene_to_file(Scenes.MODE_SELECT)
