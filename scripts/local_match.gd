class_name LocalMatch
extends RefCounted
## Rules of a local match, independent of the UI.
##
## Players take turns around the device. Each turn the player starts the
## timer, picks a letter that hasn't been used this round, says a word with it
## and confirms before the time runs out. Used letters stay locked until every
## letter has been used, then they all come back. A player who lets the time run
## out is out of the round; the last player left wins the round and scores a point.

signal turn_ready(player_index: int)
signal turn_started(player_index: int)
signal letter_selected(letter: String)
signal letters_refilled
signal player_eliminated(player_index: int)
signal round_over(winner_index: int)

enum State {
	READY, ## Waiting for the current player to start their turn.
	RUNNING, ## The current player's timer is running.
	ROUND_OVER, ## Only one player is left; waiting for the next round.
}

const TURN_SECONDS := 15.0
const ALPHABET := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"

var players: Array[String] = []
## Rounds won by each player.
var scores: Array[int] = []
var round_number := 0
var state := State.ROUND_OVER
var current_player := 0
var time_left := TURN_SECONDS
## Letter chosen in the running turn, or "" if none yet.
var selected_letter := ""

var _used_letters := {}
var _eliminated: Array[bool] = []


func _init(player_names: Array[String]) -> void:
	assert(player_names.size() >= 2, "A local match needs at least two players.")
	players = player_names.duplicate()
	scores.resize(players.size())
	scores.fill(0)


## Starts a new round with every player back in and every letter available.
## The first player rotates each round.
func start_round() -> void:
	round_number += 1
	_eliminated.resize(players.size())
	_eliminated.fill(false)
	_used_letters.clear()
	current_player = (round_number - 1) % players.size()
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


func active_player_count() -> int:
	return _eliminated.count(false)


func _time_out() -> void:
	selected_letter = ""
	_eliminated[current_player] = true
	player_eliminated.emit(current_player)
	if active_player_count() == 1:
		var winner := _eliminated.find(false)
		scores[winner] += 1
		state = State.ROUND_OVER
		round_over.emit(winner)
	else:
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
