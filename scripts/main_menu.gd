extends Control
## Start screen: entry point to the game, settings and quitting.

@onready var _play_button: Button = %PlayButton
@onready var _settings_button: Button = %SettingsButton
@onready var _quit_button: Button = %QuitButton
@onready var _version_label: Label = %VersionLabel
@onready var _logo: TextureRect = %Logo
@onready var _content: Control = $Center/Content


func _ready() -> void:
	_quit_button.visible = Platform.supports_quit()
	_version_label.text = "v%s" % ProjectSettings.get_setting("application/config/version", "")

	_play_button.pressed.connect(_on_play_pressed)
	_settings_button.pressed.connect(_on_settings_pressed)
	_quit_button.pressed.connect(_on_quit_pressed)

	_play_button.grab_focus()

	# The loading screen hands over to the menu only once per launch.
	if not GameSession.intro_played:
		GameSession.intro_played = true
		_play_intro()


func _play_intro() -> void:
	var faded: Array[CanvasItem] = [_version_label]
	for child in _content.get_children():
		if child != _logo:
			faded.append(child)
	IntroTransition.play(self, _logo, faded, OS.has_feature("web"))


func _notification(what: int) -> void:
	# Android back button/gesture: leaving the start screen closes the app.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_on_quit_pressed()


func _on_play_pressed() -> void:
	get_tree().change_scene_to_file(Scenes.MODE_SELECT)


func _on_settings_pressed() -> void:
	get_tree().change_scene_to_file(Scenes.SETTINGS)


func _on_quit_pressed() -> void:
	get_tree().quit()
