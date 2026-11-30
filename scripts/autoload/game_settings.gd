extends Node
## Stores the player's preferences in user://settings.cfg and applies them.

signal changed

const SETTINGS_PATH := "user://settings.cfg"
const MASTER_BUS := &"Master"

## Master volume, from 0.0 (muted) to 1.0.
var master_volume: float = 1.0:
	set(value):
		master_volume = clampf(value, 0.0, 1.0)
		_apply_volume()

## Name last used to play online, to fill it in next time.
var player_name := ""

## Fullscreen window mode. Only applied on desktop platforms.
var fullscreen: bool = false:
	set(value):
		fullscreen = value
		_apply_fullscreen()


func _ready() -> void:
	load_settings()


func load_settings() -> void:
	var config := ConfigFile.new()
	# A missing file just means the defaults are used.
	if config.load(SETTINGS_PATH) == OK:
		master_volume = config.get_value("audio", "master_volume", master_volume)
		fullscreen = config.get_value("display", "fullscreen", fullscreen)
		player_name = config.get_value("player", "name", player_name)
	else:
		_apply_volume()
		_apply_fullscreen()


func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "master_volume", master_volume)
	config.set_value("display", "fullscreen", fullscreen)
	config.set_value("player", "name", player_name)
	var error := config.save(SETTINGS_PATH)
	if error != OK:
		push_warning("Could not save settings: %s" % error_string(error))
	changed.emit()


func _apply_volume() -> void:
	var bus := AudioServer.get_bus_index(MASTER_BUS)
	AudioServer.set_bus_volume_linear(bus, master_volume)
	AudioServer.set_bus_mute(bus, is_zero_approx(master_volume))


func _apply_fullscreen() -> void:
	if not Platform.is_desktop() or DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(mode)
