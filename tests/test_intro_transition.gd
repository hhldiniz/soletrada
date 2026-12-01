extends "res://tests/test_case.gd"


func test_splash_logo_matches_the_splash_image() -> void:
	# tools/icon/generate_icons.py draws the emblem at 45% height, scale 0.9.
	var rect := IntroTransition.splash_logo_rect()
	assert_eq(rect.get_center(), Vector2(360, 1280 * 0.45))
	assert_eq(rect.size, Vector2(388.8, 388.8))


func test_base_sized_viewport_keeps_splash_coordinates() -> void:
	var rect := Rect2(10, 20, 30, 40)
	assert_eq(IntroTransition.splash_to_viewport(rect, Vector2(720, 1280)), rect)


func test_extra_space_centers_the_splash() -> void:
	var rect := Rect2(10, 20, 30, 40)
	# Wide window: extra width on both sides.
	assert_eq(IntroTransition.splash_to_viewport(rect, Vector2(1000, 1280)), Rect2(150, 20, 30, 40))
	# Tall phone: extra height above and below.
	assert_eq(IntroTransition.splash_to_viewport(rect, Vector2(720, 1560)), Rect2(10, 160, 30, 40))
