extends "res://tests/test_case.gd"

const ScreenLayout := preload("res://scripts/autoload/screen_layout.gd")


func test_portrait_and_tall_windows_use_full_width() -> void:
	assert_eq(ScreenLayout.column_width(Vector2(720, 1280)), 0.0)
	assert_eq(ScreenLayout.column_width(Vector2(720, 1560)), 0.0)


func test_wide_windows_use_a_portrait_column() -> void:
	assert_eq(ScreenLayout.column_width(Vector2(2048, 1280)), 720.0)
	assert_eq(ScreenLayout.column_width(Vector2(1000, 1280)), 720.0)
