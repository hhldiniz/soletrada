extends Control
## Sets up a local match: number of players and, optionally, their names.

@onready var _count_label: Label = %CountLabel
@onready var _decrease_button: Button = %DecreaseButton
@onready var _increase_button: Button = %IncreaseButton
@onready var _name_list: VBoxContainer = %NameList
@onready var _target_picker: TargetScorePicker = %TargetPicker
@onready var _error_label: Label = %ErrorLabel
@onready var _start_button: Button = %StartButton
@onready var _back_button: Button = %BackButton

var _player_count := PlayerNames.MIN_PLAYERS
## What was typed for every possible player, so lowering and raising the
## count doesn't lose names.
var _typed_names: Array[String] = []


func _ready() -> void:
	_typed_names.resize(PlayerNames.MAX_PLAYERS)
	_typed_names.fill("")
	_restore_previous_players()
	_target_picker.value = GameSession.target_score

	_decrease_button.pressed.connect(_change_player_count.bind(-1))
	_increase_button.pressed.connect(_change_player_count.bind(1))
	_start_button.pressed.connect(_on_start_pressed)
	_back_button.pressed.connect(_go_back)

	_update_player_fields()
	_start_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_go_back()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()


## Coming back from a local match keeps its players.
func _restore_previous_players() -> void:
	if GameSession.mode != GameSession.Mode.LOCAL or GameSession.players.is_empty():
		return
	_player_count = GameSession.players.size()
	for i in _player_count:
		var name := GameSession.players[i]
		_typed_names[i] = "" if name == PlayerNames.default_name(i) else name


func _change_player_count(delta: int) -> void:
	_player_count = clampi(_player_count + delta, PlayerNames.MIN_PLAYERS, PlayerNames.MAX_PLAYERS)
	_update_player_fields()


func _update_player_fields() -> void:
	_count_label.text = str(_player_count)
	_decrease_button.disabled = _player_count <= PlayerNames.MIN_PLAYERS
	_increase_button.disabled = _player_count >= PlayerNames.MAX_PLAYERS

	while _name_list.get_child_count() < _player_count:
		_name_list.add_child(_create_name_field(_name_list.get_child_count()))
	while _name_list.get_child_count() > _player_count:
		var field := _name_list.get_child(_name_list.get_child_count() - 1)
		_name_list.remove_child(field)
		field.queue_free()

	_validate_names()


func _create_name_field(index: int) -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = PlayerNames.default_name(index)
	field.text = _typed_names[index]
	field.max_length = PlayerNames.MAX_NAME_LENGTH
	field.clear_button_enabled = true
	field.text_changed.connect(_on_name_changed.bind(index))
	field.text_submitted.connect(_on_name_submitted.bind(index))
	return field


func _on_name_changed(new_text: String, index: int) -> void:
	_typed_names[index] = new_text
	_validate_names()


## Enter moves to the next name, so all names can be typed in one go.
func _on_name_submitted(_text: String, index: int) -> void:
	if index + 1 < _player_count:
		(_name_list.get_child(index + 1) as LineEdit).grab_focus()
	else:
		_name_list.get_child(index).release_focus()


func _current_names() -> Array[String]:
	return PlayerNames.resolve(_typed_names.slice(0, _player_count))


func _validate_names() -> void:
	var duplicates := PlayerNames.duplicate_indices(_current_names())
	for i in _name_list.get_child_count():
		var field := _name_list.get_child(i) as LineEdit
		field.theme_type_variation = &"InvalidLineEdit" if i in duplicates else &""

	var valid := duplicates.is_empty()
	_error_label.text = "" if valid else "Cada jogador precisa de um nome diferente."
	_start_button.disabled = not valid


func _on_start_pressed() -> void:
	GameSession.start_local(_current_names(), _target_picker.value)
	get_tree().change_scene_to_file(Scenes.MATCH)


func _go_back() -> void:
	get_tree().change_scene_to_file(Scenes.MODE_SELECT)
