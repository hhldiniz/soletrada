class_name TargetScorePicker
extends HBoxContainer
## Lets the player choose how many points win the match.

signal value_changed(points: int)

var value := LocalMatch.DEFAULT_TARGET_SCORE:
	set(points):
		value = points
		_update_buttons()

var _buttons := {}


func _ready() -> void:
	add_theme_constant_override("separation", 16)
	for points in LocalMatch.TARGET_SCORES:
		var button := Button.new()
		button.name = "Points%d" % points
		button.text = str(points)
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(96, 0)
		button.theme_type_variation = &"ChoiceButton"
		button.pressed.connect(_on_button_pressed.bind(points))
		add_child(button)
		_buttons[points] = button
	_update_buttons()


func get_button(points: int) -> Button:
	return _buttons[points]


func _on_button_pressed(points: int) -> void:
	value = points
	value_changed.emit(points)


func _update_buttons() -> void:
	for points: int in _buttons:
		_buttons[points].set_pressed_no_signal(points == value)
