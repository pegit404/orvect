extends VBoxContainer
## 掛在 SettingsPanel（VBoxContainer），使用 Tabs（TabBar）、FlightControls（GridContainer）
## 與原有 VolumeLabel、Volume、SensitivityLabel、Sensitivity、ShowHud、Fullscreen、Status。
@onready var tabs: TabBar = $Tabs
@onready var controls: GridContainer = $FlightControls
@onready var volume: HSlider = $Volume
@onready var sensitivity: HSlider = $Sensitivity
@onready var hud: CheckButton = $ShowHud
@onready var fullscreen: CheckButton = $Fullscreen


func _ready() -> void:
	tabs.add_tab("一般設定")
	tabs.add_tab("飛行操作")
	tabs.tab_changed.connect(_switch_tab)
	visibility_changed.connect(_reset_tab)
	_build_controls()
	sensitivity.min_value = Preferences.defaults.min_sensitivity
	sensitivity.max_value = Preferences.defaults.max_sensitivity
	_refresh()
	Preferences.changed.connect(_refresh)
	volume.value_changed.connect(_save.unbind(1))
	sensitivity.value_changed.connect(_save.unbind(1))
	hud.toggled.connect(_save.unbind(1))
	fullscreen.toggled.connect(_save.unbind(1))


func _reset_tab() -> void:
	if not is_visible_in_tree():
		tabs.current_tab = 0


func _switch_tab(index: int) -> void:
	controls.visible = index == 1
	for item: Control in [$VolumeLabel, volume, $SensitivityLabel, sensitivity, hud, fullscreen, $Status]:
		item.visible = index == 0


func _build_controls() -> void:
	_add_row(["move_forward", "move_back"], "前進／後退")
	_add_row(["move_left", "move_right"], "左移／右移")
	_add_row(["move_up", "move_down"], "上升／下降")
	_add_row(["roll_left", "roll_right"], "向左／向右翻滾")
	_add_row(["auto_level"], "水平回正")
	_add_row(["boost"], "按住衝刺")
	_add_row(["free_look"], "按住自由環視")
	_add_row(["assist_toggle"], "切換飛行輔助")
	_add_row(["view_toggle"], "切換遠近視角")
	_add_row(["searchlight_toggle"], "開關探照燈")
	_add_row(["interact"], "互動、抓取或放開")
	_add_row(["beacon_deploy", "beacon_recall"], "投射／回收信標")
	_add_row(["beacon_return"], "切換信標返航引導")
	_add_row(["fire_laser"], "雙砲齊射")
	_add_row(["charge_cannon"], "按住蓄力，放開發射")
	_add_row(["pause_flight"], "暫停／返回")


func _add_row(actions: Array[String], description: String) -> void:
	var bindings: PackedStringArray = []
	for action: String in actions:
		var names: PackedStringArray = []
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventKey:
				var key: String = OS.get_keycode_string(event.physical_keycode)
				names.append(key.replace("Escape", "Esc"))
			elif event is InputEventMouseButton:
				names.append("滑鼠左鍵" if event.button_index == MOUSE_BUTTON_LEFT else "滑鼠右鍵")
		bindings.append(" 或 ".join(names))
	var keys: Label = Label.new()
	keys.text = " / ".join(bindings)
	keys.add_theme_color_override("font_color", Color("ffc370"))
	controls.add_child(keys)
	var caption: Label = Label.new()
	caption.text = description
	controls.add_child(caption)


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
