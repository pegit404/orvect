class_name FlightHud
extends CanvasLayer
# 掛載於 CanvasLayer。子節點見 flight_hud.tscn。只讀取星艦狀態，不修改星艦。

## 使用同層 Laser 與 Root/Status/Rows 下的 HeatBar、HeatRow/HeatValue。
const WeaponHeat := preload("res://scripts/core/weapon_cooldown.gd")
@onready var laser: Node3D = $"../Laser"
@onready var heat_bar: ProgressBar = %HeatBar
@onready var heat_value: Label = %HeatValue
@onready var heat_fill: StyleBoxFlat = %HeatBar.get_theme_stylebox("fill").duplicate()


@export var ship: Ship
@onready var crosshair: Control = $Root/Crosshair

@onready var speed_label: Label = %SpeedValue
@onready var state_label: Label = %StateValue
@onready var energy_bar: ProgressBar = %EnergyBar
@onready var energy_label: Label = %EnergyValue
@onready var hull_bar: ProgressBar = %HullBar
@onready var hull_label: Label = %HullValue
@onready var mode_label: Label = %ModeValue
@onready var salvage_label: Label = %SalvageValue
@onready var prompt: Label = %Prompt
@onready var capture_hint: Label = %CaptureHint


func _ready() -> void:
	ship.flight_reset.connect(crosshair.reset_cooldown)
	heat_bar.add_theme_stylebox_override("fill", heat_fill)


func _process(delta: float) -> void:
	speed_label.text = "%d" % roundi(ship.velocity.length())
	state_label.text = _state_text()
	energy_bar.value = ship.energy.current / ship.energy.maximum * 100.0
	energy_label.text = "%d%%" % roundi(energy_bar.value)
	hull_bar.value = ship.hull.current / ship.hull.maximum * 100.0
	hull_label.text = "%d%%" % ceili(hull_bar.value)
	_show_heat(laser.heat)
	crosshair.update_cooldown(laser.heat.remaining_ratio(), laser.settings.heat.unlock_flash_seconds, delta)
	mode_label.text = "飛行輔助：%s　視角：%s" % [ship.assist_name(), ship.camera_rig.view_name()]
	salvage_label.text = "文明殘片 × %d" % ship.interactor.collected
	if ship.hull.shield > 0.0:
		salvage_label.text += "　護盾 %d" % ceili(ship.hull.shield)
	prompt.text = _prompt_text()
	_update_crosshair()
	capture_hint.visible = Input.mouse_mode != Input.MOUSE_MODE_CAPTURED


func _show_heat(heat: WeaponHeat) -> void:
	heat_bar.value = heat.percent
	var tint: Color = Color("49dcff").lerp(Color("ffae37"), heat.percent / heat_bar.max_value)
	if heat.locked:
		tint = Color("ff5548")
	heat_fill.bg_color = tint
	heat_value.self_modulate = tint
	var status: String = ""
	if heat.locked:
		var seconds: float = ceilf(heat.seconds_until_unlock() * 10.0) / 10.0
		status = "過熱鎖定 %.1f 秒　" % seconds
	heat_value.text = "%s%d%%" % [status, floori(heat.percent)]


func _state_text() -> String:
	if ship.states.is_in(&"Boost"):
		return "推進衝刺"
	if ship.states.is_in(&"Disabled"):
		return "船體失效，正在重置"
	if ship.energy.locked:
		return "能量耗盡，請放開 Shift"
	return "巡航"


func _update_crosshair() -> void:
	var item: RigidBody3D = ship.interactor.target
	var camera: Camera3D = ship.camera_rig.camera
	var screen: Rect2 = get_viewport().get_visible_rect()
	var point: Vector2 = screen.get_center()
	crosshair.modulate = Color.WHITE
	if is_instance_valid(item) and not camera.is_position_behind(item.global_position):
		var projected: Vector2 = camera.unproject_position(item.global_position)
		if screen.has_point(projected):
			point = projected
			crosshair.modulate = Color(2.4, 0.8, 0.3) if item == ship.interactor.held else Color(1.0, 1.0, 1.4)
	if crosshair.cooldown > 0.0 or crosshair.flash_left > 0.0:
		crosshair.modulate = Color.WHITE
	crosshair.global_position = point - crosshair.size * 0.5


func _prompt_text() -> String:
	var interactor: Interactor = ship.interactor
	if not is_instance_valid(interactor.target):
		return ""
	var info: Interactable = interactor.get_info(interactor.target)
	var action: String = "F 綁定"
	if interactor.held != null:
		action = "已綁定｜F 收納" if info.can_pick_up else "已綁定｜F 放下"
	return "%s｜%s" % [info.display_name, action]
