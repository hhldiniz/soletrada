extends "res://tests/test_case.gd"


func test_single_winner() -> void:
	assert_eq(MatchResults.winners([1, 3, 2] as Array[int]), [1])


func test_tied_winners() -> void:
	assert_eq(MatchResults.winners([2, 0, 2] as Array[int]), [0, 2])


func test_nobody_scored() -> void:
	assert_eq(MatchResults.winners([0, 0] as Array[int]), [])


func test_ranking_orders_by_score_and_shares_positions() -> void:
	var ranking := MatchResults.ranking([1, 3, 1, 0, 3] as Array[int])
	var players := ranking.map(func(entry: Dictionary) -> int: return entry.player)
	var positions := ranking.map(func(entry: Dictionary) -> int: return entry.position)
	assert_eq(players, [1, 4, 0, 2, 3])
	assert_eq(positions, [1, 1, 3, 3, 5])
	assert_eq(ranking[0].score, 3)
