class_name LetterWheel
extends Container
## The alphabet laid out in a circle around a central button, with a ring
## between them that shows the remaining time.

signal letter_pressed(letter: String)
signal center_pressed

const LETTER_SIZE_RATIO := 0.095
const CENTER_SIZE_RATIO := 0.44
const RING_GAP := 22.0
const RING_WIDTH := 10.0
const TRACK_COLOR := Color(1, 1, 1, 0.12)

## Fraction of the ring that is filled, from 0.0 to 1.0.
var progress := 1.0:
	set(value):
		progress = clampf(value, 0.0, 1.0)
		queue_redraw()
var progress_color := Color.WHITE:
	set(value):
		progress_color = value
		queue_redraw()

var center_button: Button
var time_label: Label
var action_label: Label

var _letter_buttons := {}


func _ready() -> void:
	for letter in LocalMatch.ALPHABET:
		var button := Button.new()
		button.name = "Letter" + letter
		button.text = letter
		button.toggle_mode = true
		button.theme_type_variation = &"LetterButton"
		# The match plays its own sounds for letters and the center button.
		button.set_meta(Sounds.SILENT, true)
		button.pressed.connect(letter_pressed.emit.bind(letter))
		add_child(button)
		_letter_buttons[letter] = button

	center_button = Button.new()
	center_button.name = "CenterButton"
	center_button.theme_type_variation = &"CenterButton"
	center_button.set_meta(Sounds.SILENT, true)
	center_button.pressed.connect(center_pressed.emit)
	add_child(center_button)

	var labels := VBoxContainer.new()
	labels.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	labels.alignment = BoxContainer.ALIGNMENT_CENTER
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	labels.add_theme_constant_override("separation", 0)
	center_button.add_child(labels)

	time_label = Label.new()
	time_label.theme_type_variation = &"TimerLabel"
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	labels.add_child(time_label)

	action_label = Label.new()
	action_label.theme_type_variation = &"CenterActionLabel"
	action_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	labels.add_child(action_label)


func get_letter_button(letter: String) -> Button:
	return _letter_buttons[letter]


func _get_minimum_size() -> Vector2:
	return Vector2(320, 320)


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		_layout_buttons()


func _layout_buttons() -> void:
	var side := minf(size.x, size.y)
	var middle := size / 2.0
	var letter_size := Vector2.ONE * side * LETTER_SIZE_RATIO
	var radius := (side - letter_size.x) / 2.0 - 4.0
	var count := LocalMatch.ALPHABET.length()
	for i in count:
		# Start at the top and go clockwise.
		var angle := -PI / 2.0 + TAU * i / count
		var position_on_circle := middle + Vector2.from_angle(angle) * radius
		fit_child_in_rect(_letter_buttons[LocalMatch.ALPHABET[i]], Rect2(position_on_circle - letter_size / 2.0, letter_size))

	var center_size := Vector2.ONE * side * CENTER_SIZE_RATIO
	fit_child_in_rect(center_button, Rect2(middle - center_size / 2.0, center_size))
	queue_redraw()


func _draw() -> void:
	var side := minf(size.x, size.y)
	var middle := size / 2.0
	var radius := side * CENTER_SIZE_RATIO / 2.0 + RING_GAP
	draw_arc(middle, radius, 0.0, TAU, 128, TRACK_COLOR, RING_WIDTH, true)
	if progress > 0.0:
		draw_arc(middle, radius, -PI / 2.0, -PI / 2.0 + TAU * progress, 128, progress_color, RING_WIDTH, true)
