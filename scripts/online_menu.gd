extends Control
## Online play: create a room, or join a friend's room with the invite they
## sent, then send them back the reply this screen shows.

@onready var _name_field: LineEdit = %NameField
@onready var _create_button: Button = %CreateButton
@onready var _join_section: Control = %JoinSection
@onready var _invite_field: LineEdit = %InviteField
@onready var _paste_invite_button: Button = %PasteInviteButton
@onready var _join_button: Button = %JoinButton
@onready var _reply_section: Control = %ReplySection
@onready var _reply_field: LineEdit = %ReplyField
@onready var _copy_reply_button: Button = %CopyReplyButton
@onready var _share_reply_button: Button = %ShareReplyButton
@onready var _status_label: Label = %StatusLabel
@onready var _back_button: Button = %BackButton

var _joining := false
var _clipboard := ClipboardReader.new()


func _ready() -> void:
	_name_field.max_length = PlayerNames.MAX_NAME_LENGTH
	_name_field.text = GameSettings.player_name
	_show_status(OnlineRoom.notice, true)
	OnlineRoom.notice = ""

	_name_field.text_changed.connect(_on_input_changed.unbind(1))
	_invite_field.text_changed.connect(_on_input_changed.unbind(1))
	_invite_field.text_submitted.connect(_on_join_pressed.unbind(1))
	_create_button.pressed.connect(_on_create_pressed)
	_paste_invite_button.pressed.connect(_on_paste_invite_pressed)
	_join_button.pressed.connect(_on_join_pressed)
	_copy_reply_button.pressed.connect(_on_copy_reply_pressed)
	_share_reply_button.pressed.connect(func() -> void:
		Share.share_text(Share.reply_message(_reply_field.text), "Resposta para o Soletrada"))
	_back_button.pressed.connect(_go_back)
	OnlineRoom.reply_ready.connect(_on_reply_ready)
	OnlineRoom.joined.connect(_on_joined)
	OnlineRoom.join_failed.connect(_on_join_failed)

	_update_controls()
	if _name_field.text.is_empty():
		_name_field.grab_focus()
	else:
		_create_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_go_back()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()


func _on_input_changed() -> void:
	_show_status("")
	_update_controls()


func _update_controls() -> void:
	var has_name := not _name_field.text.strip_edges().is_empty()
	_create_button.disabled = _joining or not has_name
	_join_button.disabled = _joining or not has_name or _invite_field.text.strip_edges().is_empty()
	_name_field.editable = not _joining
	_invite_field.editable = not _joining
	_paste_invite_button.disabled = _joining
	_join_section.visible = not _joining
	_reply_section.visible = _joining and not _reply_field.text.is_empty()
	_back_button.text = "Cancelar" if _joining else "Voltar"


func _on_create_pressed() -> void:
	_remember_name()
	var error := OnlineRoom.create_room(_name_field.text)
	if error == OK:
		get_tree().change_scene_to_file(Scenes.ONLINE_LOBBY)
	elif error == ERR_UNAVAILABLE:
		_show_status("O modo on-line não está disponível neste aparelho.", true)
	else:
		_show_status("Não foi possível criar a sala (%s)." % error_string(error), true)


func _on_paste_invite_pressed() -> void:
	_clipboard.read(func(text: String) -> void:
		if not is_inside_tree():
			return
		if text.strip_edges().is_empty():
			_show_status("Não deu para ler a área de transferência. Toque no campo e cole o convite.", true)
			return
		_invite_field.text = text.strip_edges()
		_on_input_changed())


func _on_join_pressed() -> void:
	if _join_button.disabled:
		return
	_remember_name()
	var problem := OnlineRoom.join_with_invite(_name_field.text, _invite_field.text)
	if not problem.is_empty():
		_show_status(problem, true)
		return
	_joining = true
	_reply_field.text = ""
	_show_status("Preparando a resposta…")
	_update_controls()


func _on_reply_ready(code: String) -> void:
	_reply_field.text = code
	_show_status("Mande a resposta para o anfitrião e espere ele conectar você.")
	_update_controls()
	_share_reply_button.grab_focus()


func _on_copy_reply_pressed() -> void:
	DisplayServer.clipboard_set(_reply_field.text)
	_copy_reply_button.text = "Copiada!"
	get_tree().create_timer(2.0).timeout.connect(func() -> void:
		if is_instance_valid(_copy_reply_button):
			_copy_reply_button.text = "Copiar")


func _on_joined() -> void:
	get_tree().change_scene_to_file(Scenes.ONLINE_LOBBY)


func _on_join_failed(reason: String) -> void:
	_joining = false
	_reply_field.text = ""
	_show_status(reason, true)
	_update_controls()


func _show_status(text: String, is_error := false) -> void:
	_status_label.theme_type_variation = &"ErrorLabel" if is_error else &"SubtitleLabel"
	_status_label.text = text


func _remember_name() -> void:
	GameSettings.player_name = _name_field.text.strip_edges()
	GameSettings.save_settings()


func _go_back() -> void:
	if _joining:
		# Cancel joining and stay here.
		OnlineRoom.leave_room()
		_joining = false
		_reply_field.text = ""
		_show_status("")
		_update_controls()
		return
	OnlineRoom.leave_room()
	get_tree().change_scene_to_file(Scenes.MODE_SELECT)
