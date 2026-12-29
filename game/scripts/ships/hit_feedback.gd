extends Node3D
## 掛在 Ship 下的 HitFeedback，讀取同層 Hull 與 CameraRig/SpringArm3D/Camera3D。
## 預設子節點為 Sparks、Flash、Alert/Edges、Alert/Message。

@onready var hull: Hull = $"../Hull"
@onready var camera: Camera3D = $"../CameraRig/SpringArm3D/Camera3D"
@onready var sparks: CPUParticles3D = $Sparks
@onready var flash: OmniLight3D = $Flash
@onready var edges: ColorRect = $Alert/Edges
@onready var message: Label = $Alert/Message

const FX: JSON = preload("res://data/ship_hit_feedback.json")
var _settings: Dictionary = FX.data
var _previous: float = 0.0
var _age: float = 0.0
var _strength: float = 0.0
var _impact: Vector2 = Vector2.ZERO
var _environment: Vector2 = Vector2.ZERO
var _weapon: Vector2 = Vector2.ZERO


func _ready() -> void:
	_previous = hull.current
	hull.changed.connect(_on_hull_changed)
	_clear()


func _on_hull_changed(current: float, maximum: float) -> void:
	var loss: float = _previous - current
	_previous = current
	if current == maximum:
		_environment = Vector2.ZERO
		_clear()
		return
	if loss <= 0.0:
		return
	_age = 0.0
	_strength = clampf(loss / (maximum * float(_settings.full_effect_fraction)), 0.25, 1.0)
	message.text = "艦體失效" if current <= 0.0 else "裝甲受損  −%d" % ceili(loss)
	sparks.show()
	sparks.restart()
	sparks.emitting = true
	flash.show()
	edges.show()
	message.show()
	set_process(true)
	_process(0.0)


func _process(delta: float) -> void:
	_age += delta
	var shake: float = maxf(0.0, 1.0 - _age / float(_settings.shake_seconds))
	var offset: float = _strength * shake * shake * float(_settings.shake_distance)
	# 只移動攝影機視點，不改變船體朝向或環視角度。
	_impact = Vector2(cos(_age * 83.0), sin(_age * 117.0)) * offset
	_update_camera()
	var fade: float = maxf(0.0, 1.0 - _age / float(_settings.alert_seconds))
	edges.modulate.a = fade * fade * (0.5 + 0.5 * _strength)
	message.modulate.a = smoothstep(0.0, 0.45, fade)
	flash.light_energy = _strength * shake * shake * float(_settings.flash_energy)
	if fade <= 0.0:
		_clear()


# 各來源單獨清零，避免射擊結束時清掉受擊或撤離震動。
func environment_offset(offset: Vector2) -> void:
	_environment = offset
	_update_camera()


func weapon_offset(offset: Vector2) -> void:
	_weapon = offset
	_update_camera()


func _update_camera() -> void:
	var total: Vector2 = (_impact + _environment + _weapon).limit_length(float(_settings.shake_distance))
	camera.h_offset = total.x
	camera.v_offset = total.y


func _clear() -> void:
	set_process(false)
	_impact = Vector2.ZERO
	_update_camera()
	sparks.emitting = false
	sparks.hide()
	flash.hide()
	edges.hide()
	message.hide()
