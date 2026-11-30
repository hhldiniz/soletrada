extends "res://tests/test_case.gd"


func _new_match(count := 3) -> LocalMatch:
	var names: Array[String] = []
	for i in count:
		names.append(PlayerNames.default_name(i))
	var local_match := LocalMatch.new(names)
	local_match.start_round()
	return local_match


## Plays one successful turn with the given letter.
func _answer(local_match: LocalMatch, letter: String) -> void:
	local_match.start_turn()
	local_match.select_letter(letter)
	local_match.confirm_answer()


func _time_out(local_match: LocalMatch) -> void:
	local_match.start_turn()
	local_match.advance_time(LocalMatch.TURN_SECONDS)


func test_round_starts_ready_with_first_player() -> void:
	var m := _new_match()
	assert_eq(m.round_number, 1)
	assert_eq(m.state, LocalMatch.State.READY)
	assert_eq(m.current_player, 0)
	assert_eq(m.scores, [0, 0, 0])


func test_alphabet_has_26_letters() -> void:
	assert_eq(LocalMatch.ALPHABET.length(), 26)


func test_letters_only_selectable_while_running() -> void:
	var m := _new_match()
	assert_false(m.select_letter("A"), "before the turn starts")
	m.start_turn()
	assert_eq(m.state, LocalMatch.State.RUNNING)
	assert_eq(m.time_left, LocalMatch.TURN_SECONDS)
	assert_true(m.select_letter("A"))
	assert_eq(m.selected_letter, "A")


func test_selection_can_change_before_confirming() -> void:
	var m := _new_match()
	m.start_turn()
	m.select_letter("A")
	m.select_letter("B")
	m.confirm_answer()
	assert_true(m.is_letter_used("B"))
	assert_false(m.is_letter_used("A"))


func test_invalid_letters_are_rejected() -> void:
	var m := _new_match()
	m.start_turn()
	for letter in ["a", "AB", "1", "", "Ç"]:
		assert_false(m.select_letter(letter), "letter '%s'" % letter)


func test_confirm_requires_a_letter() -> void:
	var m := _new_match()
	m.start_turn()
	assert_false(m.can_confirm())
	m.confirm_answer()
	assert_eq(m.state, LocalMatch.State.RUNNING)
	assert_eq(m.current_player, 0)


func test_confirm_locks_letter_and_passes_turn() -> void:
	var m := _new_match()
	_answer(m, "M")
	assert_true(m.is_letter_used("M"))
	assert_eq(m.current_player, 1)
	assert_eq(m.state, LocalMatch.State.READY)
	assert_eq(m.time_left, LocalMatch.TURN_SECONDS)
	m.start_turn()
	assert_false(m.select_letter("M"), "used letter")


func test_timer_only_runs_during_turn() -> void:
	var m := _new_match()
	m.advance_time(100.0)
	assert_eq(m.state, LocalMatch.State.READY)
	m.start_turn()
	m.advance_time(LocalMatch.TURN_SECONDS - 0.1)
	assert_eq(m.state, LocalMatch.State.RUNNING)
	assert_true(m.time_left > 0.0)


func test_time_out_eliminates_and_skips_player() -> void:
	var m := _new_match()
	var eliminated: Array[int] = []
	m.player_eliminated.connect(func(i: int) -> void: eliminated.append(i))
	m.start_turn()
	m.select_letter("A")
	m.advance_time(LocalMatch.TURN_SECONDS)
	assert_eq(eliminated, [0])
	assert_true(m.is_eliminated(0))
	assert_false(m.is_letter_used("A"), "letter of a failed turn stays available")
	assert_eq(m.current_player, 1)
	_answer(m, "B")
	_answer(m, "C")
	assert_eq(m.current_player, 1, "player 0 is skipped")


func test_last_player_left_wins_round() -> void:
	var m := _new_match()
	var winners: Array[int] = []
	m.round_over.connect(func(i: int) -> void: winners.append(i))
	_answer(m, "A")  # Player 0 answers.
	_time_out(m)  # Player 1 is out.
	_time_out(m)  # Player 2 is out; player 0 wins.
	assert_eq(winners, [0])
	assert_eq(m.state, LocalMatch.State.ROUND_OVER)
	assert_eq(m.scores, [1, 0, 0])
	m.start_turn()
	assert_eq(m.state, LocalMatch.State.ROUND_OVER, "no turns after the round ends")


func test_letters_refill_when_all_used() -> void:
	var m := _new_match(2)
	var refills := [0]
	m.letters_refilled.connect(func() -> void: refills[0] += 1)
	for letter in LocalMatch.ALPHABET.left(-1):
		_answer(m, letter)
	assert_eq(refills[0], 0)
	assert_true(m.is_letter_used("A"))
	_answer(m, "Z")
	assert_eq(refills[0], 1)
	for letter in LocalMatch.ALPHABET:
		assert_false(m.is_letter_used(letter), "letter %s after refill" % letter)


func test_next_round_resets_and_rotates_first_player() -> void:
	var m := _new_match()
	_answer(m, "A")
	_time_out(m)
	_time_out(m)
	m.start_round()
	assert_eq(m.round_number, 2)
	assert_eq(m.current_player, 1)
	assert_eq(m.active_player_count(), 3)
	assert_false(m.is_letter_used("A"))
	assert_eq(m.scores, [1, 0, 0], "scores are kept")


func test_forfeit_of_current_player_passes_turn() -> void:
	var m := _new_match()
	var left: Array[int] = []
	var eliminated: Array[int] = []
	m.player_left.connect(func(i: int) -> void: left.append(i))
	m.player_eliminated.connect(func(i: int) -> void: eliminated.append(i))
	m.start_turn()
	m.select_letter("A")
	m.forfeit(0)
	assert_eq(left, [0])
	assert_eq(eliminated, [], "leaving is not a time out")
	assert_true(m.is_eliminated(0))
	assert_eq(m.current_player, 1)
	assert_eq(m.state, LocalMatch.State.READY)


func test_forfeit_of_waiting_player_keeps_turn() -> void:
	var m := _new_match()
	m.start_turn()
	m.forfeit(2)
	assert_eq(m.current_player, 0)
	assert_eq(m.state, LocalMatch.State.RUNNING)
	m.select_letter("A")
	m.confirm_answer()
	assert_eq(m.current_player, 1)
	_answer(m, "B")
	assert_eq(m.current_player, 0, "player 2 is skipped")


func test_forfeit_can_end_the_round() -> void:
	var m := _new_match(2)
	var winners: Array[int] = []
	m.round_over.connect(func(i: int) -> void: winners.append(i))
	m.forfeit(1)
	assert_eq(winners, [0])
	assert_eq(m.scores, [1, 0])
	assert_eq(m.state, LocalMatch.State.ROUND_OVER)


func test_players_who_left_stay_out_of_next_rounds() -> void:
	var m := _new_match()
	m.forfeit(1)
	_time_out(m)  # Player 0 out, player 2 wins.
	assert_eq(m.state, LocalMatch.State.ROUND_OVER)
	m.start_round()
	assert_true(m.is_eliminated(1))
	assert_eq(m.active_player_count(), 2)
	assert_eq(m.remaining_player_count(), 2)
	assert_eq(m.current_player, 2, "round 2 would start with player 1, who left")


func test_snapshot_round_trip() -> void:
	var m := _new_match()
	_answer(m, "Q")
	_time_out(m)
	m.start_turn()
	m.select_letter("R")
	m.advance_time(4.0)
	var mirror := LocalMatch.new(["x", "y"] as Array[String])
	mirror.apply_snapshot(m.to_snapshot())
	assert_eq(mirror.players, m.players)
	assert_eq(mirror.state, LocalMatch.State.RUNNING)
	assert_eq(mirror.current_player, 2)
	assert_eq(mirror.selected_letter, "R")
	assert_true(is_equal_approx(mirror.time_left, LocalMatch.TURN_SECONDS - 4.0))
	assert_true(mirror.is_letter_used("Q"))
	assert_false(mirror.is_letter_used("R"))
	assert_true(mirror.is_eliminated(1))
	assert_eq(mirror.to_snapshot(), m.to_snapshot())


func test_reaching_target_score_ends_the_match() -> void:
	var m := LocalMatch.new(["A", "B"] as Array[String], 2)
	var over := [0]
	m.match_over.connect(func() -> void: over[0] += 1)
	m.start_round()
	_time_out(m)  # A out, B wins round 1.
	assert_eq(m.state, LocalMatch.State.ROUND_OVER)
	assert_eq(over[0], 0)
	m.start_round()  # B starts round 2.
	_time_out(m)  # B out, A wins: 1-1.
	m.start_round()  # A starts round 3.
	_answer(m, "A")
	_time_out(m)  # B out, A wins: 2-1.
	assert_eq(m.scores, [2, 1])
	assert_eq(m.state, LocalMatch.State.MATCH_OVER)
	assert_eq(over[0], 1)
	assert_false(m.ended_early)
	m.start_round()
	assert_eq(m.round_number, 3, "no rounds after the match is over")


func test_end_match_early() -> void:
	var m := _new_match()
	var over := [0]
	m.match_over.connect(func() -> void: over[0] += 1)
	m.start_turn()
	m.select_letter("A")
	m.end_match()
	assert_eq(m.state, LocalMatch.State.MATCH_OVER)
	assert_true(m.ended_early)
	assert_eq(m.selected_letter, "")
	m.advance_time(100.0)
	assert_eq(m.active_player_count(), 3, "no time outs after the end")
	m.end_match()
	assert_eq(over[0], 1, "ending twice emits once")


func test_forfeit_after_match_over_changes_nothing() -> void:
	var m := _new_match()
	m.end_match()
	m.forfeit(0)
	assert_eq(m.state, LocalMatch.State.MATCH_OVER)
	assert_true(m.has_left(0))


func test_target_score_in_snapshot() -> void:
	var m := LocalMatch.new(["A", "B"] as Array[String], 7)
	m.start_round()
	m.end_match()
	var mirror := LocalMatch.new(["x", "y"] as Array[String])
	mirror.apply_snapshot(m.to_snapshot())
	assert_eq(mirror.target_score, 7)
	assert_true(mirror.ended_early)
	assert_eq(mirror.state, LocalMatch.State.MATCH_OVER)
