extends "res://tests/test_case.gd"


func test_resolve_trims_and_fills_defaults() -> void:
	var typed: Array[String] = ["  Ana ", "", "Bruno", "   "]
	assert_eq(PlayerNames.resolve(typed), ["Ana", "Jogador 2", "Bruno", "Jogador 4"])


func test_duplicates_ignore_case() -> void:
	var names: Array[String] = ["Ana", "bruno", "ANA", "Carla", "Bruno"]
	assert_eq(PlayerNames.duplicate_indices(names), [0, 1, 2, 4])


func test_no_duplicates() -> void:
	var names: Array[String] = ["Ana", "Bia", "Jogador 3"]
	assert_true(PlayerNames.duplicate_indices(names).is_empty())
