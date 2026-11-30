extends Node
## The match being set up or played, shared across screens.

enum Mode { NONE, LOCAL, ONLINE }

var mode := Mode.NONE
## Player names in turn order. Only used in local mode for now.
var players: Array[String] = []


func start_local(player_names: Array[String]) -> void:
	mode = Mode.LOCAL
	players = player_names.duplicate()


func start_online() -> void:
	mode = Mode.ONLINE
	players.clear()
