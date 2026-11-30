extends Control
## Final results of a match: who won and everyone's points.

const ACCENT_COLOR := Color(0.976471, 0.780392, 0.309804)

@onready var _winner_label: Label = %WinnerLabel
@onready var _detail_label: Label = %DetailLabel
@onready var _ranking_list: VBoxContainer = %RankingList
@onready var _status_label: Label = %StatusLabel
@onready var _primary_button: Button = %PrimaryButton
@onready var _secondary_button: Button = %SecondaryButton

var _online := false


func _ready() -> void:
	var results := GameSession.final_results
	if results.is_empty():
		get_tree().change_scene_to_file.call_deferred(Scenes.MAIN_MENU)
		return
	_online = GameSession.mode == GameSession.Mode.ONLINE

	var players: Array[String] = []
	players.assign(results.players)
	var scores: Array[int] = []
	scores.assign(results.scores)
	var winners := MatchResults.winners(scores)
	_winner_label.text = _winner_text(players, winners)
	if results.ended_early:
		_detail_label.text = "A partida foi encerrada antes da meta de %d pontos." % results.target_score
	else:
		_detail_label.text = "Primeira pessoa a fazer %d pontos." % results.target_score
	if not winners.is_empty():
		Sounds.play(&"match_win")
	for entry in MatchResults.ranking(scores):
		_ranking_list.add_child(_create_row(players[entry.player], entry.score, entry.position, winners.has(entry.player)))

	if _online:
		_primary_button.text = "Voltar à sala"
		_primary_button.visible = OnlineRoom.is_in_room()
		OnlineRoom.match_started.connect(_on_match_started)
		OnlineRoom.room_closed.connect(_on_room_closed)
	_primary_button.pressed.connect(_on_primary_pressed)
	_secondary_button.pressed.connect(_go_to_main_menu)
	(_primary_button if _primary_button.visible else _secondary_button).grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back_requested()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_on_back_requested()


static func _winner_text(players: Array[String], winners: Array[int]) -> String:
	if winners.is_empty():
		return "Ninguém fez pontos."
	if winners.size() == 1:
		return "%s venceu!" % players[winners[0]]
	var names := PackedStringArray()
	for i in winners:
		names.append(players[i])
	var last := names[names.size() - 1]
	names.remove_at(names.size() - 1)
	return "Empate entre %s e %s!" % [", ".join(names), last]


func _create_row(player_name: String, score: int, position: int, is_winner: bool) -> Control:
	var row := PanelContainer.new()
	row.theme_type_variation = &"RankRowWinner" if is_winner else &"RankRow"
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 20)
	row.add_child(line)

	var place := Label.new()
	place.text = "%dº" % position
	place.custom_minimum_size = Vector2(64, 0)
	if position == 1:
		place.add_theme_color_override("font_color", ACCENT_COLOR)
	line.add_child(place)

	var name_label := Label.new()
	name_label.text = player_name
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.add_child(name_label)

	var score_label := Label.new()
	score_label.text = "%d %s" % [score, "ponto" if score == 1 else "pontos"]
	line.add_child(score_label)
	return row


func _on_primary_pressed() -> void:
	if _online:
		get_tree().change_scene_to_file(Scenes.ONLINE_LOBBY)
	else:
		# Same players and target score as the match that just ended.
		get_tree().change_scene_to_file(Scenes.MATCH)


func _on_back_requested() -> void:
	if _primary_button.visible:
		_on_primary_pressed()
	else:
		_go_to_main_menu()


## The host started a new match while this player was still here.
func _on_match_started() -> void:
	GameSession.start_online()
	get_tree().change_scene_to_file(Scenes.MATCH)


func _on_room_closed(reason: String) -> void:
	_primary_button.hide()
	_status_label.text = reason
	_status_label.show()
	_secondary_button.grab_focus()


func _go_to_main_menu() -> void:
	if _online:
		OnlineRoom.leave_room()
	get_tree().change_scene_to_file(Scenes.MAIN_MENU)
