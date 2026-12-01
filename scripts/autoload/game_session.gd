extends Node
## The match being set up or played, shared across screens.

enum Mode { NONE, LOCAL, ONLINE }

var mode := Mode.NONE
## Player names in turn order. Only used in local mode.
var players: Array[String] = []
## Points needed to win a local match.
var target_score := LocalMatch.DEFAULT_TARGET_SCORE
## Outcome of the last match, for the final results screen:
## { "players": Array[String], "scores": Array[int], "target_score": int, "ended_early": bool }
var final_results := {}
## Whether the main menu already played the loading screen transition.
var intro_played := false


func start_local(player_names: Array[String], points_to_win: int) -> void:
	mode = Mode.LOCAL
	players = player_names.duplicate()
	target_score = points_to_win


func start_online() -> void:
	mode = Mode.ONLINE
	players.clear()


func save_results(finished_match: LocalMatch) -> void:
	final_results = {
		"players": finished_match.players.duplicate(),
		"scores": finished_match.scores.duplicate(),
		"target_score": finished_match.target_score,
		"ended_early": finished_match.ended_early,
	}
