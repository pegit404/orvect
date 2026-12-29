extends AudioStreamPlayer3D
## 掛在 Ship/PlasmaFeedback（艦體原點），無子節點。使用同層 Visual 和 HitFeedback。
const Feedback := preload("res://scripts/ships/hit_feedback.gd")
const DATA: JSON = preload("res://data/ship_stats.json")
@onready var _visual: Node3D = $"../Visual"
@onready var _feedback: Feedback = $"../HitFeedback"
var _settings: Dictionary = DATA.data.laser.feedback
var _rest: Vector3
var _kick: Vector3
var _age: float = 0.0


func _ready() -> void:
	_rest = _visual.position
	volume_db = _settings.volume_db
	unit_size = _settings.unit_m
	max_polyphony = int(_settings.voices)
	set_physics_process(false)


var _strength: float = 1.0


func fire(local_direction: Vector3, strength: float = 1.0) -> void:
	_strength = strength
	# 一次雙砲齊射只觸發一次。快速連點重啟包絡，避免位移累積。
	play()
	_age = 0.0
	_kick = -local_direction.normalized() * float(_settings.recoil_m) * strength
	_apply()
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	_age += delta
	_apply()
	if _age >= maxf(float(_settings.return_seconds), float(_settings.shake_seconds)):
		set_physics_process(false)


func _apply() -> void:
	# 保持砲口閃光期間的出膛姿態，再平滑回位。僅移動模型，碰撞與航向不變。
	var settle: float = smoothstep(float(DATA.data.laser.flash_seconds), float(_settings.return_seconds), _age)
	_visual.position = _rest + _kick * (1.0 - settle)
	var fade: float = maxf(0.0, 1.0 - _age / float(_settings.shake_seconds))
	var phase: float = TAU * float(_settings.frequency_hz) * _age
	var wave: Vector2 = Vector2(0.45 * sin(phase * 0.73), cos(phase))
	_feedback.weapon_offset(wave * float(_settings.shake_m) * _strength * fade * fade)


func reset() -> void:
	stop()
	set_physics_process(false)
	_visual.position = _rest
	_feedback.weapon_offset(Vector2.ZERO)
