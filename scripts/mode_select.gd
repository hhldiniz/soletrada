extends Control
## Lets the player choose between local and online play.

@onready var _local_button: Button = %LocalButton
@onready var _online_button: Button = %OnlineButton
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	_local_button.pressed.connect(_on_local_pressed)
	_online_button.pressed.connect(_on_online_pressed)
	_back_button.pressed.connect(_go_back)

	_local_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_go_back()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()


func _on_local_pressed() -> void:
	get_tree().change_scene_to_file(Scenes.LOCAL_SETUP)


func _on_online_pressed() -> void:
	# Online play is not implemented yet: go straight to the placeholder.
	GameSession.start_online()
	get_tree().change_scene_to_file(Scenes.ONLINE_PLACEHOLDER)


func _go_back() -> void:
	get_tree().change_scene_to_file(Scenes.MAIN_MENU)
