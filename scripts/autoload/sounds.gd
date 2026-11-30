extends Node
## Plays the game's sound effects (see tools/sounds/generate_sounds.py).
##
## Every button plays a click when pressed, unless it has the SILENT metadata
## because it plays a sound of its own. Sounds go to the Master bus, so the
## volume setting applies to them.

const SOUNDS := {
	&"click": "res://assets/sounds/click.wav",
	&"select": "res://assets/sounds/select.wav",
	&"turn_start": "res://assets/sounds/turn_start.wav",
	&"confirm": "res://assets/sounds/confirm.wav",
	&"tick": "res://assets/sounds/tick.wav",
	&"tick_urgent": "res://assets/sounds/tick_urgent.wav",
	&"time_up": "res://assets/sounds/time_up.wav",
	&"refill": "res://assets/sounds/refill.wav",
	&"round_win": "res://assets/sounds/round_win.wav",
	&"match_win": "res://assets/sounds/match_win.wav",
	&"join": "res://assets/sounds/join.wav",
}
## Metadata that keeps a button from playing the automatic click.
const SILENT := &"silent"
## How many sounds can play at the same time.
const VOICES := 8

## Emitted for every sound played (useful for tests and debugging).
signal played(sound: StringName)

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next_player := 0


func _ready() -> void:
	# Loaded here rather than preloaded, so the files are only read once imported.
	for sound: StringName in SOUNDS:
		_streams[sound] = load(SOUNDS[sound])
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	get_tree().node_added.connect(_on_node_added)


## Plays a sound; pitch_variation randomizes the pitch slightly (e.g. 0.05 for
## ±5%) so repeated sounds don't feel mechanical.
func play(sound: StringName, pitch_variation := 0.0) -> void:
	var stream: AudioStream = _streams.get(sound)
	if stream == null:
		push_warning("Unknown sound: %s" % sound)
		return
	var player := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	player.stream = stream
	player.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	player.play()
	played.emit(sound)


func _on_node_added(node: Node) -> void:
	if node is BaseButton and not node.has_meta(SILENT):
		(node as BaseButton).pressed.connect(play.bind(&"click", 0.05))
