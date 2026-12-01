class_name IntroTransition
extends CanvasLayer
## Hands the loading screen over to the main menu.
##
## Its first frame looks like the loading screen (the boot splash, and on the
## web also the page's loading bar), so the switch to the game is seamless.
## Then the bar fades out, the logo flies to its place in the menu, and the
## menu fades in.
##
## The layout constants below must match the splash drawn by
## tools/icon/generate_icons.py and the web loading bar styled in the Web
## export preset's head include (export_presets.cfg).

## Size of the splash image, which is fitted ("Keep") into the window.
const SPLASH_SIZE := Vector2(720, 1280)
## Center and size of the logo (assets/logo.tres) inside the splash.
const SPLASH_LOGO_CENTER := Vector2(360, 576)
const SPLASH_LOGO_SIZE := 432.0 * 0.9
## The web loading bar inside the splash: centered, 85% down.
const SPLASH_BAR_RECT := Rect2(180, 1083, 360, 10)
const BAR_BACKGROUND := Color(1, 1, 1, 0.15)
const BAR_FILL := Color(0.976471, 0.780392, 0.309804)

const HOLD_TIME := 0.15
const BAR_FADE_TIME := 0.3
const MOVE_TIME := 0.6
const MENU_FADE_TIME := 0.4

signal finished

var _logo := TextureRect.new()
var _bar: Panel
var _target: Control
var _faded: Array[CanvasItem] = []


## Covers `screen` with the loading screen look and animates into it:
## `logo` is where the logo lands, `faded` fade in afterwards. The loading bar
## is shown only when `show_bar` is true (the web build, where the page drew
## one while downloading).
static func play(screen: Node, logo: Control, faded: Array[CanvasItem], show_bar: bool) -> IntroTransition:
	var intro := IntroTransition.new()
	intro._target = logo
	intro._faded = faded
	if show_bar:
		intro._bar = _make_bar()
	screen.add_child(intro)
	return intro


## Where a rectangle of the splash ends up in a viewport of `visible_size`:
## the viewport keeps the base aspect, so the splash fills the base area,
## centered in any extra space.
static func splash_to_viewport(rect: Rect2, visible_size: Vector2) -> Rect2:
	return Rect2(rect.position + (visible_size - SPLASH_SIZE) / 2.0, rect.size)


static func splash_logo_rect() -> Rect2:
	var size := Vector2(SPLASH_LOGO_SIZE, SPLASH_LOGO_SIZE)
	return Rect2(SPLASH_LOGO_CENTER - size / 2.0, size)


static func _make_bar() -> Panel:
	var bar := Panel.new()
	bar.add_theme_stylebox_override("panel", _bar_style(BAR_BACKGROUND))
	var fill := Panel.new()
	fill.add_theme_stylebox_override("panel", _bar_style(BAR_FILL))
	fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(fill)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bar


static func _bar_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(int(SPLASH_BAR_RECT.size.y / 2.0))
	return style


func _ready() -> void:
	layer = 10
	var visible_size := get_viewport().get_visible_rect().size

	_logo.texture = _target.get(&"texture") as Texture2D
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var start := splash_to_viewport(splash_logo_rect(), visible_size)
	_logo.position = start.position
	_logo.size = start.size
	add_child(_logo)

	if _bar:
		var bar_rect := splash_to_viewport(SPLASH_BAR_RECT, visible_size)
		_bar.position = bar_rect.position
		_bar.size = bar_rect.size
		add_child(_bar)

	_target.self_modulate.a = 0.0
	for item in _faded:
		item.modulate.a = 0.0
	_animate()


func _animate() -> void:
	# Start timing once the first frames are on screen: the first frame after
	# loading can take long, and the tween would skip ahead to make up for it.
	for i in 2:
		await RenderingServer.frame_post_draw
	var tween := create_tween()
	tween.tween_interval(HOLD_TIME)
	if _bar:
		tween.tween_property(_bar, "modulate:a", 0.0, BAR_FADE_TIME)
	await tween.finished

	# The menu has been laid out by now (ScreenLayout fits it deferred).
	var end := _logo_target_rect()
	tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_logo, "position", end.position, MOVE_TIME)
	tween.tween_property(_logo, "size", end.size, MOVE_TIME)
	await tween.finished

	_target.self_modulate.a = 1.0
	_logo.hide()
	tween = create_tween().set_parallel()
	for item in _faded:
		tween.tween_property(item, "modulate:a", 1.0, MENU_FADE_TIME)
	await tween.finished
	finished.emit()
	queue_free()


## The square the logo is drawn in by the target (keep aspect, centered).
func _logo_target_rect() -> Rect2:
	var rect := _target.get_global_rect()
	var side := minf(rect.size.x, rect.size.y)
	return Rect2(rect.get_center() - Vector2(side, side) / 2.0, Vector2(side, side))
