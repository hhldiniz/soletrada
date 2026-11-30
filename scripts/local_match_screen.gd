extends Control
## Plays a local match on one device, following the rules in LocalMatch.

enum OverlayMode { PAUSE, ROUND_OVER }

const WARNING_SECONDS := 5.0
const ACCENT_COLOR := Color(0.976471, 0.780392, 0.309804)
const WARNING_COLOR := Color(1, 0.45, 0.45)
const DARK_TEXT_COLOR := Color(0.0862745, 0.129412, 0.243137)
const MUTED_TEXT_COLOR := Color(1, 1, 1, 0.6)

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
var _overlay_mode := OverlayMode.PAUSE
## Something that happened at the end of the previous turn, shown with the next one.
var _notice := ""


func _ready() -> void:
	var players := GameSession.players
	if players.size() < PlayerNames.MIN_PLAYERS:
		# Opened directly (e.g. from the editor): play with default names.
		players = PlayerNames.resolve(["", ""] as Array[String])
	_match = LocalMatch.new(players)
	_match.turn_ready.connect(_on_turn_ready)
	_match.turn_started.connect(_on_turn_started)
	_match.letter_selected.connect(_on_letter_selected)
	_match.letters_refilled.connect(_on_letters_refilled)
	_match.player_eliminated.connect(_on_player_eliminated)
	_match.round_over.connect(_on_round_over)

	_wheel.letter_pressed.connect(_on_letter_pressed)
	_wheel.center_pressed.connect(_on_center_pressed)
	_pause_button.pressed.connect(_pause)
	_overlay_primary.pressed.connect(_on_overlay_primary_pressed)
	_overlay_secondary.pressed.connect(_leave_match)

	_overlay.hide()
	_match.start_round()


func _process(delta: float) -> void:
	if _overlay.visible:
		return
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
			# Don't let the timer run while the game is in the background.
			if is_node_ready() and _match.state == LocalMatch.State.RUNNING:
				_pause()


func _on_turn_ready(player_index: int) -> void:
	_turn_label.text = "Vez de %s" % _match.players[player_index]
	var hint := "Toque em Começar quando estiver pronto."
	_info_label.text = hint if _notice.is_empty() else "%s\n%s" % [_notice, hint]
	_notice = ""
	_refresh()


func _on_turn_started(_player_index: int) -> void:
	_info_label.text = "Escolha uma letra e fale uma palavra com ela."
	_refresh()


func _on_letter_selected(letter: String) -> void:
	_info_label.text = "Letra %s: fale a palavra e toque em Pronto!" % letter
	_refresh()


func _on_letters_refilled() -> void:
	_notice = "Todas as letras foram usadas e voltaram para o círculo."


func _on_player_eliminated(player_index: int) -> void:
	_notice = "Tempo esgotado! %s está fora da rodada." % _match.players[player_index]


func _on_round_over(winner_index: int) -> void:
	_turn_label.text = "Fim da rodada"
	_info_label.text = _notice
	_refresh()
	_show_overlay(
		OverlayMode.ROUND_OVER,
		"%s venceu a rodada!" % _match.players[winner_index],
		"%s\n\nPlacar\n%s" % [_notice, _scoreboard_text()],
		"Próxima rodada",
	)
	_notice = ""


func _on_letter_pressed(letter: String) -> void:
	_match.select_letter(letter)
	# Undo the toggle if the letter wasn't accepted (e.g. turn not started).
	_refresh()


func _on_center_pressed() -> void:
	match _match.state:
		LocalMatch.State.READY:
			_match.start_turn()
		LocalMatch.State.RUNNING:
			_match.confirm_answer()


func _on_back_requested() -> void:
	if not _overlay.visible:
		_pause()
	elif _overlay_mode == OverlayMode.PAUSE:
		_resume()
	else:
		_leave_match()


func _on_overlay_primary_pressed() -> void:
	if _overlay_mode == OverlayMode.PAUSE:
		_resume()
	else:
		_overlay.hide()
		_match.start_round()
		_wheel.center_button.grab_focus()


func _pause() -> void:
	if _overlay.visible:
		return
	_show_overlay(OverlayMode.PAUSE, "Partida pausada", "O tempo está parado.", "Continuar")


func _resume() -> void:
	_overlay.hide()
	_wheel.center_button.grab_focus()


func _leave_match() -> void:
	get_tree().change_scene_to_file(Scenes.LOCAL_SETUP)


func _show_overlay(mode: OverlayMode, title: String, body: String, primary_text: String) -> void:
	_overlay_mode = mode
	_overlay_title.text = title
	_overlay_body.text = body.strip_edges()
	_overlay_primary.text = primary_text
	_overlay.show()
	_overlay_primary.grab_focus()


func _scoreboard_text() -> String:
	var order := range(_match.players.size())
	order.sort_custom(func(a: int, b: int) -> bool: return _match.scores[a] > _match.scores[b])
	var lines := PackedStringArray()
	for i: int in order:
		var points := _match.scores[i]
		lines.append("%s: %d %s" % [_match.players[i], points, "ponto" if points == 1 else "pontos"])
	return "\n".join(lines)


func _refresh() -> void:
	_round_label.text = "Rodada %d" % _match.round_number
	_refresh_players()
	_refresh_wheel()
	_update_timer()


func _refresh_players() -> void:
	for chip in _player_list.get_children():
		_player_list.remove_child(chip)
		chip.queue_free()
	for i in _match.players.size():
		var chip := Label.new()
		chip.text = "%s · %d" % [_match.players[i], _match.scores[i]]
		if _match.is_eliminated(i):
			chip.theme_type_variation = &"PlayerChipOut"
		elif i == _match.current_player and _match.state != LocalMatch.State.ROUND_OVER:
			chip.theme_type_variation = &"PlayerChipCurrent"
		else:
			chip.theme_type_variation = &"PlayerChip"
		_player_list.add_child(chip)


func _refresh_wheel() -> void:
	for letter in LocalMatch.ALPHABET:
		var button := _wheel.get_letter_button(letter)
		button.disabled = _match.is_letter_used(letter)
		button.set_pressed_no_signal(letter == _match.selected_letter)

	var center := _wheel.center_button
	match _match.state:
		LocalMatch.State.READY:
			center.disabled = false
			_wheel.action_label.text = "Começar"
		LocalMatch.State.RUNNING:
			center.disabled = not _match.can_confirm()
			_wheel.action_label.text = "Pronto!" if _match.can_confirm() else "Escolha uma letra"
		LocalMatch.State.ROUND_OVER:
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
