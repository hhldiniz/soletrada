extends Node
## Keeps screens in a portrait column on wide windows (desktop browsers,
## landscape tablets), instead of stretching them sideways.
##
## Each screen is a full-window Control. When the window is wider than the
## base portrait aspect, it is narrowed to a centered column of that aspect;
## the default clear color fills the sides with the same background color.

func _ready() -> void:
	get_tree().root.child_entered_tree.connect(_on_root_child_entered)
	get_tree().root.size_changed.connect(_fit_screens)
	# The first screen can be added and the window resized before this runs.
	_fit_screens.call_deferred()


## Width of the column for the current window, or 0 to use the full width.
static func column_width(visible_size: Vector2) -> float:
	var base_width: float = ProjectSettings.get_setting("display/window/size/viewport_width")
	var base_height: float = ProjectSettings.get_setting("display/window/size/viewport_height")
	var width := visible_size.y * base_width / base_height
	return width if visible_size.x > width + 1.0 else 0.0


func _on_root_child_entered(node: Node) -> void:
	if node is Control:
		_fit.call_deferred(node)


func _fit_screens() -> void:
	for child in get_tree().root.get_children():
		if child is Control:
			_fit(child)


func _fit(screen: Control) -> void:
	var width := column_width(get_tree().root.get_visible_rect().size)
	if is_zero_approx(width):
		screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return
	screen.anchor_left = 0.5
	screen.anchor_right = 0.5
	screen.anchor_top = 0.0
	screen.anchor_bottom = 1.0
	screen.offset_left = -width / 2.0
	screen.offset_right = width / 2.0
	screen.offset_top = 0.0
	screen.offset_bottom = 0.0
