extends Node
## 自動載入 Preferences，不需子節點。偏好與航行進度分開儲存。
signal changed
var defaults: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/settings.json"))
var volume: int
var sensitivity: int
var hud: bool
var fullscreen: bool
var voice: bool
var saved: bool = true
var _path: String = ""


func _ready() -> void:
	open_settings("" if DisplayServer.get_name() == "headless" else "user://settings.cfg")


func open_settings(path: String) -> void:
	_path = path
	saved = true
	var config: ConfigFile = ConfigFile.new()
	if not path.is_empty() and FileAccess.file_exists(path) and config.load(path) != OK:
		config.clear()
	volume = clampi(_read(config, "volume"), 0, 100)
	sensitivity = clampi(_read(config, "sensitivity"), int(defaults.min_sensitivity), int(defaults.max_sensitivity))
	hud = _read(config, "hud")
	fullscreen = _read(config, "fullscreen")
	voice = _read(config, "voice")
	_apply()


func _read(config: ConfigFile, key: String) -> Variant:
	var value: Variant = config.get_value("settings", key, defaults[key])
	if defaults[key] is bool:
		return value if value is bool else defaults[key]
	return value if value is int else int(defaults[key])


func commit() -> void:
	var config: ConfigFile = ConfigFile.new()
	for key: String in ["volume", "sensitivity", "hud", "fullscreen", "voice"]:
		config.set_value("settings", key, get(key))
	saved = _path.is_empty() or config.save(_path) == OK
	_apply()


func _apply() -> void:
	AudioServer.set_bus_mute(0, volume == 0)
	if volume > 0:
		AudioServer.set_bus_volume_linear(0, volume / 100.0)
	if DisplayServer.get_name() != "headless":
		var active: bool = get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
		if fullscreen != active:
			get_window().mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
		if volume == 0 and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
			DisplayServer.tts_stop()
	changed.emit()
