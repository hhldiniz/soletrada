extends Control
## Placeholder for the game screen until gameplay is implemented.

@onready var _session_label: Label = %SessionLabel
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	_session_label.text = _describe_session()
	_back_button.pressed.connect(_go_back)
	_back_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_go_back()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()


func _describe_session() -> String:
	match GameSession.mode:
		GameSession.Mode.LOCAL:
			return "Modo local · %d jogadores\n%s" % [
				GameSession.players.size(),
				"\n".join(PackedStringArray(GameSession.players)),
			]
		GameSession.Mode.ONLINE:
			return "Modo on-line"
	return ""


func _go_back() -> void:
	var previous := Scenes.LOCAL_SETUP if GameSession.mode == GameSession.Mode.LOCAL else Scenes.MODE_SELECT
	get_tree().change_scene_to_file(previous)
