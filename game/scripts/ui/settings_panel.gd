extends VBoxContainer
## 掛載於 SettingsPanel，使用同名場景內的音量、靈敏度、全螢幕與飛行資訊控制項。
@onready var volume: HSlider = $Volume
@onready var sensitivity: HSlider = $Sensitivity
@onready var hud: CheckButton = $ShowHud
@onready var fullscreen: CheckButton = $Fullscreen


func _ready() -> void:
	sensitivity.min_value = Preferences.defaults.min_sensitivity
	sensitivity.max_value = Preferences.defaults.max_sensitivity
	_refresh()
	Preferences.changed.connect(_refresh)
	volume.value_changed.connect(_save.unbind(1))
	sensitivity.value_changed.connect(_save.unbind(1))
	hud.toggled.connect(_save.unbind(1))
	fullscreen.toggled.connect(_save.unbind(1))


func _refresh() -> void:
	volume.set_value_no_signal(Preferences.volume)
	sensitivity.set_value_no_signal(Preferences.sensitivity)
	hud.set_pressed_no_signal(Preferences.hud)
	fullscreen.set_pressed_no_signal(Preferences.fullscreen)
	($VolumeLabel as Label).text = "主音量　%d%%" % Preferences.volume
	($SensitivityLabel as Label).text = "滑鼠靈敏度　%d%%" % Preferences.sensitivity
	($Status as Label).text = "變更會自動儲存" if Preferences.saved else "無法儲存設定，本次仍會套用"


func _save() -> void:
	Preferences.volume = int(volume.value)
	Preferences.sensitivity = int(sensitivity.value)
	Preferences.hud = hud.button_pressed
	Preferences.fullscreen = fullscreen.button_pressed
	Preferences.commit()
