extends Control
## Plays a match: locally on one device, where this screen runs the rules, or
## online, where the host runs them and OnlineRoom keeps this device in sync.

enum OverlayMode { PAUSE, ROUND_OVER }

const WARNING_SECONDS := 5.0
const ACCENT_COLOR := Color(0.976471, 0.780392, 0.309804)
const WARNING_COLOR := Color(1, 0.45, 0.45)
const DARK_TEXT_COLOR := Color(0.0862745, 0.129412, 0.243137)
const MUTED_TEXT_COLOR := Color(1, 1, 1, 0.6)
## Time to see who won the last round before the final results.
const FINAL_RESULTS_DELAY := 2.0
## The countdown ticks during the last seconds of a turn, faster-sounding at the end.
const TICK_SECONDS := 5
const URGENT_TICK_SECONDS := 3

@onready var _round_label: Label = %RoundLabel
@onready var _pause_button: Button = %PauseButton
@onready var _player_list: HFlowContainer = %PlayerList
@onready var _turn_label: Label = %TurnLabel
@onready var _info_label: Label = %InfoLabel
@onready var _wheel: LetterWheel = %LetterWheel
@onready var _overlay: Control = %Overlay
@onready var _overlay_title: Label = %OverlayTitle
@onready var _overlay_body: Label = %OverlayBody
@onready var _overlay_primary: Button = %OverlayPrimaryButton
@onready var _overlay_secondary: Button = %OverlaySecondaryButton

var _match: LocalMatch
var _online := false
var _overlay_mode := OverlayMode.PAUSE
## Something that happened at the end of the previous turn, shown until the
## next turn starts.
var _notice := ""
## Last second of the countdown that ticked, so each second ticks once.
var _last_tick_second := -1


func _ready() -> void:
	_online = GameSession.mode == GameSession.Mode.ONLINE
	if _online:
		if not OnlineRoom.in_match:
			get_tree().change_scene_to_file.call_deferred(Scenes.ONLINE_MENU)
			return
		_match = OnlineRoom.current_match
		OnlineRoom.state_changed.connect(_refresh)
		OnlineRoom.room_closed.connect(_on_room_closed.unbind(1))
		_pause_button.text = "Sair"
	else:
		var players := GameSession.players
		if players.size() < PlayerNames.MIN_PLAYERS:
			# Opened directly (e.g. from the editor): play with default names.
			players = PlayerNames.resolve(["", ""] as Array[String])
		_match = LocalMatch.new(players, GameSession.target_score)

	_match.turn_started.connect(_on_turn_started)
	_match.letters_refilled.connect(_on_letters_refilled)
	_match.player_eliminated.connect(_on_player_eliminated)
	_match.player_left.connect(_on_player_left)
	_match.round_over.connect(_on_round_over)
	_match.match_over.connect(_on_match_over)
	_match.turn_ready.connect(_refresh.unbind(1))
	_match.letter_selected.connect(_on_letter_selected)
	_match.answer_confirmed.connect(_on_answer_confirmed)

	_wheel.letter_pressed.connect(_on_letter_pressed)
	_wheel.center_pressed.connect(_on_center_pressed)
	_pause_button.pressed.connect(_open_pause)
	_overlay_primary.pressed.connect(_on_overlay_primary_pressed)
	_overlay_secondary.pressed.connect(_on_overlay_secondary_pressed)

	_overlay.hide()
	if _online:
		_refresh()
	else:
		_match.start_round()
	if _can_act():
		_wheel.center_button.grab_focus()


func _process(delta: float) -> void:
	if _match == null:
		return
	# Online, OnlineRoom runs the timer; locally the pause overlay stops it.
	if not _online and not _overlay.visible:
		_match.advance_time(delta)
	_update_timer()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back_requested()
	elif event is InputEventKey and event.pressed and not event.echo and not _overlay.visible:
		# Desktop shortcut: typing a letter picks it.
		var key := OS.get_keycode_string((event as InputEventKey).keycode)
		if key.length() == 1 and LocalMatch.ALPHABET.contains(key):
			get_viewport().set_input_as_handled()
			_on_letter_pressed(key)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_on_back_requested()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			# Locally, don't let the timer run while the game is in the background.
			# Online the match goes on for the others.
			if not _online and _match != null and _match.state == LocalMatch.State.RUNNING:
				_open_pause()


## Whether this device can play the current turn.
func _can_act() -> bool:
	return not _online or OnlineRoom.my_player_index() == _match.current_player


# --- Match events ---

func _on_turn_started(_player_index: int) -> void:
	_notice = ""
	Sounds.play(&"turn_start")
	_refresh()


func _on_letter_selected(_letter: String) -> void:
	Sounds.play(&"select", 0.05)
	_refresh()


func _on_answer_confirmed(_player_index: int) -> void:
	Sounds.play(&"confirm")


func _on_letters_refilled() -> void:
	_notice = "Todas as letras foram usadas e voltaram para o círculo."
	Sounds.play(&"refill")
	_refresh()


func _on_player_eliminated(player_index: int) -> void:
	_notice = "Tempo esgotado! %s está fora da rodada." % _match.players[player_index]
	Sounds.play(&"time_up")
	_refresh()


func _on_player_left(player_index: int) -> void:
	_notice = "%s saiu da partida." % _match.players[player_index]
	_refresh()


func _on_round_over(winner_index: int) -> void:
	var title := "Rodada encerrada"
	if winner_index >= 0:
		title = "%s venceu a rodada!" % _match.players[winner_index]
		Sounds.play(&"round_win")
	_show_overlay(OverlayMode.ROUND_OVER, title, "%s\n\nPlacar\n%s" % [_notice, _scoreboard_text()])
	_notice = ""
	_refresh()


func _on_match_over() -> void:
	GameSession.save_results(_match)
	if _overlay.visible and _overlay_mode == OverlayMode.ROUND_OVER:
		_overlay_title.text = "%s venceu a partida!" % _overlay_title.text.trim_suffix(" venceu a rodada!")
	_refresh()
	if _match.ended_early:
		_show_final_results.call_deferred()
	else:
		get_tree().create_timer(FINAL_RESULTS_DELAY).timeout.connect(_show_final_results)


func _show_final_results() -> void:
	if is_inside_tree():
		get_tree().change_scene_to_file(Scenes.FINAL_RESULTS)


func _on_room_closed() -> void:
	get_tree().change_scene_to_file(Scenes.ONLINE_MENU)


# --- Player input ---

func _on_letter_pressed(letter: String) -> void:
	if _can_act():
		if _online:
			OnlineRoom.request_select_letter(letter)
		else:
			_match.select_letter(letter)
	# Undo the button's own toggle until the match confirms the letter.
	_refresh()


func _on_center_pressed() -> void:
	if not _can_act():
		return
	match _match.state:
		LocalMatch.State.READY:
			if _online:
				OnlineRoom.request_start_turn()
			else:
				_match.start_turn()
		LocalMatch.State.RUNNING:
			if _online:
				OnlineRoom.request_confirm_answer()
			else:
				_match.confirm_answer()


func _on_back_requested() -> void:
	if not _overlay.visible:
		_open_pause()
	elif _overlay_mode == OverlayMode.PAUSE:
		_close_overlay()
	else:
		_on_overlay_secondary_pressed()


func _open_pause() -> void:
	if _overlay.visible:
		return
	if _match.state == LocalMatch.State.MATCH_OVER:
		return
	if not _online:
		_show_overlay(OverlayMode.PAUSE, "Partida pausada", "O tempo está parado.")
	elif OnlineRoom.is_host:
		_show_overlay(OverlayMode.PAUSE, "Encerrar a partida?", "A partida termina para todos, e vence quem tiver mais pontos.")
	else:
		_show_overlay(OverlayMode.PAUSE, "Sair da sala?", "A partida continua para os outros jogadores.")


func _on_overlay_primary_pressed() -> void:
	if _overlay_mode == OverlayMode.PAUSE:
		_close_overlay()
	elif not _online:
		_close_overlay()
		_match.start_round()
	elif OnlineRoom.is_host:
		_close_overlay()
		OnlineRoom.start_next_round()


func _on_overlay_secondary_pressed() -> void:
	if not _online:
		_match.end_match()
	elif OnlineRoom.is_host:
		OnlineRoom.end_match_early()
	else:
		OnlineRoom.leave_room()
		get_tree().change_scene_to_file(Scenes.ONLINE_MENU)


# --- Display ---

func _show_overlay(mode: OverlayMode, title: String, body: String) -> void:
	_overlay_mode = mode
	_overlay_title.text = title
	_overlay_body.text = body.strip_edges()
	_overlay.show()
	_refresh_overlay_buttons()
	if _overlay_primary.visible and not _overlay_primary.disabled:
		_overlay_primary.grab_focus()
	elif _overlay_secondary.visible:
		_overlay_secondary.grab_focus()


func _close_overlay() -> void:
	_overlay.hide()
	if _can_act():
		_wheel.center_button.grab_focus()


func _refresh_overlay_buttons() -> void:
	var match_over := _match.state == LocalMatch.State.MATCH_OVER
	_overlay_primary.visible = not match_over
	_overlay_secondary.visible = not match_over
	var waiting_for_host := _overlay_mode == OverlayMode.ROUND_OVER and _online and not OnlineRoom.is_host
	_overlay_primary.disabled = waiting_for_host
	if _overlay_mode == OverlayMode.PAUSE:
		_overlay_primary.text = "Continuar"
	else:
		_overlay_primary.text = "Esperando o anfitrião…" if waiting_for_host else "Próxima rodada"
	if not _online or OnlineRoom.is_host:
		_overlay_secondary.text = "Encerrar partida"
	else:
		_overlay_secondary.text = "Sair da sala"


func _scoreboard_text() -> String:
	var order := range(_match.players.size())
	order.sort_custom(func(a: int, b: int) -> bool: return _match.scores[a] > _match.scores[b])
	var lines := PackedStringArray()
	for i: int in order:
		var points := _match.scores[i]
		lines.append("%s: %d %s" % [_match.players[i], points, "ponto" if points == 1 else "pontos"])
	return "\n".join(lines)


func _refresh() -> void:
	if _match == null:
		return
	# Online, the next round starts on the host: close its round-over panel here too.
	var between_rounds := _match.state == LocalMatch.State.ROUND_OVER or _match.state == LocalMatch.State.MATCH_OVER
	if _overlay.visible and _overlay_mode == OverlayMode.ROUND_OVER and not between_rounds:
		_close_overlay()
	_round_label.text = "Rodada %d · meta: %d pontos" % [_match.round_number, _match.target_score]
	_pause_button.disabled = _match.state == LocalMatch.State.MATCH_OVER
	if _overlay.visible:
		_refresh_overlay_buttons()
	_refresh_texts()
	_refresh_players()
	_refresh_wheel()
	_update_timer()


func _refresh_texts() -> void:
	var player := _match.players[_match.current_player]
	var my_turn := _can_act()
	var hint := ""
	match _match.state:
		LocalMatch.State.READY, LocalMatch.State.RUNNING:
			_turn_label.text = "Sua vez, %s!" % player if _online and my_turn else "Vez de %s" % player
			if _match.state == LocalMatch.State.READY:
				hint = "Toque em Começar quando estiver pronto." if my_turn else "Esperando %s começar." % player
			elif _match.selected_letter.is_empty():
				hint = "Escolha uma letra e fale uma palavra com ela." if my_turn else "%s está escolhendo uma letra." % player
			elif my_turn:
				hint = "Letra %s: fale a palavra e toque em Pronto!" % _match.selected_letter
			else:
				hint = "%s escolheu a letra %s." % [player, _match.selected_letter]
		LocalMatch.State.ROUND_OVER:
			_turn_label.text = "Fim da rodada"
		LocalMatch.State.MATCH_OVER:
			_turn_label.text = "Fim de jogo"
	var lines := PackedStringArray()
	for line in [_notice, hint]:
		if not line.is_empty():
			lines.append(line)
	_info_label.text = "\n".join(lines)


func _refresh_players() -> void:
	for chip in _player_list.get_children():
		_player_list.remove_child(chip)
		chip.queue_free()
	var my_index := OnlineRoom.my_player_index() if _online else -1
	for i in _match.players.size():
		var chip := Label.new()
		chip.text = "%s · %d" % [_match.players[i], _match.scores[i]]
		if i == my_index:
			chip.text += " (você)"
		if _match.is_eliminated(i):
			chip.theme_type_variation = &"PlayerChipOut"
		elif i == _match.current_player and (_match.state == LocalMatch.State.READY or _match.state == LocalMatch.State.RUNNING):
			chip.theme_type_variation = &"PlayerChipCurrent"
		else:
			chip.theme_type_variation = &"PlayerChip"
		_player_list.add_child(chip)


func _refresh_wheel() -> void:
	var can_act := _can_act()
	for letter in LocalMatch.ALPHABET:
		var button := _wheel.get_letter_button(letter)
		button.disabled = _match.is_letter_used(letter)
		button.set_pressed_no_signal(letter == _match.selected_letter)
		# Other players watch the turn without being able to touch it.
		button.mouse_filter = Control.MOUSE_FILTER_STOP if can_act else Control.MOUSE_FILTER_IGNORE
		button.focus_mode = Control.FOCUS_ALL if can_act else Control.FOCUS_NONE

	var center := _wheel.center_button
	center.focus_mode = Control.FOCUS_ALL if can_act else Control.FOCUS_NONE
	if not can_act and center.has_focus():
		center.release_focus()
	match _match.state:
		LocalMatch.State.READY:
			center.disabled = not can_act
			_wheel.action_label.text = "Começar" if can_act else "Aguarde"
		LocalMatch.State.RUNNING:
			center.disabled = not (can_act and _match.can_confirm())
			if not can_act:
				_wheel.action_label.text = "Aguarde"
			else:
				_wheel.action_label.text = "Pronto!" if _match.can_confirm() else "Escolha uma letra"
		LocalMatch.State.ROUND_OVER, LocalMatch.State.MATCH_OVER:
			center.disabled = true
			_wheel.action_label.text = ""
	var text_color := MUTED_TEXT_COLOR if center.disabled else DARK_TEXT_COLOR
	_wheel.time_label.add_theme_color_override("font_color", text_color)
	_wheel.action_label.add_theme_color_override("font_color", text_color)


func _update_timer() -> void:
	var running := _match.state == LocalMatch.State.RUNNING
	_wheel.time_label.text = str(ceili(_match.time_left))
	_wheel.progress = _match.time_left / LocalMatch.TURN_SECONDS
	_wheel.progress_color = WARNING_COLOR if running and _match.time_left <= WARNING_SECONDS else ACCENT_COLOR
	_tick_countdown(running)


func _tick_countdown(running: bool) -> void:
	if not running:
		_last_tick_second = -1
		return
	var second := ceili(_match.time_left)
	if second == _last_tick_second or second <= 0 or second > TICK_SECONDS:
		return
	_last_tick_second = second
	Sounds.play(&"tick_urgent" if second <= URGENT_TICK_SECONDS else &"tick")
