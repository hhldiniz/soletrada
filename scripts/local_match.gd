class_name LocalMatch
extends RefCounted
## Rules of a local match, independent of the UI.
##
## Players take turns around the device. Each turn the player starts the
## timer, picks a letter that hasn't been used this round, says a word with it
## and confirms before the time runs out. Used letters stay locked until every
## letter has been used, then they all come back. A player who lets the time run
## out is out of the round; the last player left wins the round and scores a point.
## A player who leaves the match (e.g. disconnects online) is out for good.
## The first player to reach the target score wins the match; the match can also
## be ended early, and then whoever has the most points wins.

signal turn_ready(player_index: int)
signal turn_started(player_index: int)
signal letter_selected(letter: String)
## The player said their word and confirmed it; the turn passes next.
signal answer_confirmed(player_index: int)
signal letters_refilled
signal player_eliminated(player_index: int)
signal player_left(player_index: int)
## winner_index is -1 if nobody is left (everyone else left the match).
signal round_over(winner_index: int)
## The match is over: someone reached the target score or it was ended early.
## See MatchResults for the winners.
signal match_over

enum State {
	READY, ## Waiting for the current player to start their turn.
	RUNNING, ## The current player's timer is running.
	ROUND_OVER, ## Only one player is left; waiting for the next round.
	MATCH_OVER, ## The match is over; no more rounds.
}

const TURN_SECONDS := 15.0
const ALPHABET := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const TARGET_SCORES: Array[int] = [3, 5, 7]
const DEFAULT_TARGET_SCORE := 3

var players: Array[String] = []
## Rounds won by each player.
var scores: Array[int] = []
## Points needed to win the match.
var target_score := DEFAULT_TARGET_SCORE
## Whether the match was ended before anyone reached the target score.
var ended_early := false
var round_number := 0
var state := State.ROUND_OVER
var current_player := 0
var time_left := TURN_SECONDS
## Letter chosen in the running turn, or "" if none yet.
var selected_letter := ""

var _used_letters := {}
var _eliminated: Array[bool] = []
var _left: Array[bool] = []


func _init(player_names: Array[String], points_to_win := DEFAULT_TARGET_SCORE) -> void:
	assert(player_names.size() >= 2, "A local match needs at least two players.")
	assert(points_to_win > 0, "The target score must be positive.")
	players = player_names.duplicate()
	target_score = points_to_win
	scores.resize(players.size())
	scores.fill(0)
	_left.resize(players.size())
	_left.fill(false)


## Starts a new round with every remaining player back in and every letter
## available. The first player rotates each round.
func start_round() -> void:
	if state == State.MATCH_OVER:
		return
	assert(remaining_player_count() > 0, "Everyone left the match.")
	round_number += 1
	_eliminated = _left.duplicate()
	_used_letters.clear()
	current_player = (round_number - 1) % players.size()
	while _left[current_player]:
		current_player = (current_player + 1) % players.size()
	_prepare_turn()


func start_turn() -> void:
	if state != State.READY:
		return
	state = State.RUNNING
	time_left = TURN_SECONDS
	selected_letter = ""
	turn_started.emit(current_player)


## Chooses the letter for the running turn. It can be changed until the
## answer is confirmed. Returns whether the letter was accepted.
func select_letter(letter: String) -> bool:
	if state != State.RUNNING or letter.length() != 1 or not ALPHABET.contains(letter) or is_letter_used(letter):
		return false
	selected_letter = letter
	letter_selected.emit(letter)
	return true


func can_confirm() -> bool:
	return state == State.RUNNING and not selected_letter.is_empty()


## The player said their word: locks the letter and passes the turn.
func confirm_answer() -> void:
	if not can_confirm():
		return
	_used_letters[selected_letter] = true
	selected_letter = ""
	answer_confirmed.emit(current_player)
	if _used_letters.size() == ALPHABET.length():
		_used_letters.clear()
		letters_refilled.emit()
	_pass_turn()


## Runs the timer; called every frame with the elapsed seconds.
func advance_time(delta: float) -> void:
	if state != State.RUNNING:
		return
	time_left = maxf(time_left - delta, 0.0)
	if is_zero_approx(time_left):
		_time_out()


func is_letter_used(letter: String) -> bool:
	return _used_letters.has(letter)


func is_eliminated(player_index: int) -> bool:
	return _eliminated[player_index]


func has_left(player_index: int) -> bool:
	return _left[player_index]


## Players still in the current round.
func active_player_count() -> int:
	return _eliminated.count(false)


## Players who haven't left the match.
func remaining_player_count() -> int:
	return _left.count(false)


## Ends the match before anyone reaches the target score.
func end_match() -> void:
	if state == State.MATCH_OVER:
		return
	ended_early = true
	selected_letter = ""
	state = State.MATCH_OVER
	match_over.emit()


## The player left the match for good: they are out of the current round and
## won't take part in the next ones.
func forfeit(player_index: int) -> void:
	if _left[player_index]:
		return
	_left[player_index] = true
	player_left.emit(player_index)
	if (state == State.READY or state == State.RUNNING) and not _eliminated[player_index]:
		_eliminate(player_index)


## The match state, to send to other devices (see apply_snapshot).
func to_snapshot() -> Dictionary:
	return {
		"players": players,
		"scores": scores,
		"target_score": target_score,
		"ended_early": ended_early,
		"round_number": round_number,
		"state": state,
		"current_player": current_player,
		"time_left": time_left,
		"selected_letter": selected_letter,
		"used_letters": "".join(PackedStringArray(_used_letters.keys())),
		"eliminated": _eliminated,
		"left": _left,
	}


## Replaces the whole state with a snapshot from to_snapshot(), without
## emitting signals.
func apply_snapshot(snapshot: Dictionary) -> void:
	players.assign(snapshot.players)
	scores.assign(snapshot.scores)
	target_score = snapshot.target_score
	ended_early = snapshot.ended_early
	round_number = snapshot.round_number
	state = snapshot.state
	current_player = snapshot.current_player
	time_left = snapshot.time_left
	selected_letter = snapshot.selected_letter
	_used_letters.clear()
	for letter in String(snapshot.used_letters):
		_used_letters[letter] = true
	_eliminated.assign(snapshot.eliminated)
	_left.assign(snapshot.left)


func _time_out() -> void:
	player_eliminated.emit(current_player)
	_eliminate(current_player)


func _eliminate(player_index: int) -> void:
	var was_current := player_index == current_player
	if was_current:
		selected_letter = ""
	_eliminated[player_index] = true
	if active_player_count() <= 1:
		var winner := _eliminated.find(false)
		if winner >= 0:
			scores[winner] += 1
		state = State.ROUND_OVER
		round_over.emit(winner)
		if winner >= 0 and scores[winner] >= target_score:
			state = State.MATCH_OVER
			match_over.emit()
	elif was_current:
		_pass_turn()


func _pass_turn() -> void:
	var next := current_player
	for i in players.size():
		next = (next + 1) % players.size()
		if not _eliminated[next]:
			break
	current_player = next
	_prepare_turn()


func _prepare_turn() -> void:
	state = State.READY
	time_left = TURN_SECONDS
	selected_letter = ""
	turn_ready.emit(current_player)
