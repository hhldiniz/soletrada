extends Control
## Lets the player change and persist their preferences.

@onready var _volume_slider: HSlider = %VolumeSlider
@onready var _volume_value: Label = %VolumeValue
@onready var _fullscreen_row: Control = %FullscreenRow
@onready var _fullscreen_toggle: CheckButton = %FullscreenToggle
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	_volume_slider.value = GameSettings.master_volume * 100.0
	_update_volume_label()
	_fullscreen_row.visible = Platform.is_desktop()
	_fullscreen_toggle.button_pressed = GameSettings.fullscreen

	_volume_slider.value_changed.connect(_on_volume_changed)
	# Let the player hear the new volume.
	_volume_slider.drag_ended.connect(Sounds.play.bind(&"select").unbind(1))
	_fullscreen_toggle.toggled.connect(_on_fullscreen_toggled)
	_back_button.pressed.connect(_go_back)

	_volume_slider.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_go_back()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()


func _on_volume_changed(value: float) -> void:
	GameSettings.master_volume = value / 100.0
	_update_volume_label()


func _on_fullscreen_toggled(enabled: bool) -> void:
	GameSettings.fullscreen = enabled


func _update_volume_label() -> void:
	_volume_value.text = "%d%%" % roundi(_volume_slider.value)


func _go_back() -> void:
	GameSettings.save_settings()
	get_tree().change_scene_to_file(Scenes.MAIN_MENU)
