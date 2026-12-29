extends RefCounted
## 飛行手感計算（混合式 6DOF 的簡化版，暫定）。
## 數值來自 res://data/flight_tuning.json。這裡只做數學，不依賴場景節點，方便測試。
##
## 三級飛行輔助的差別只在「阻尼」：
## - 輔助：沒有推進的方向會很快停下，轉向時自動修正側滑。
## - 進階：部分修正，保留一些慣性。
## - 全手動：阻尼為 0，放開按鍵後速度完全保留。

const TUNING_PATH := "res://data/flight_tuning.json"

var thrust_accel: float = 0.0
var max_speed: float = 0.0
var boost_multiplier: float = 1.0
var mouse_sensitivity: float = 0.0
var turn_rate: float = 0.0
var roll_speed: float = 0.0
var roll_acceleration: float
var roll_damping: float
var level_rate: float
var hull_level_delay: float
var hull_level_rate: float
var hull_level_limit: float
var level_tolerance: float
var bank_rate: float
var bank_degrees: float = 0.0
var assist_levels: Array = []
var camera_settings: Dictionary
var camera_views: Array = []
var camera_follow_speed: float = 0.0
var free_look_return_speed: float = 0.0
var free_look_pitch_limit: float = 0.0


func _init(path: String = TUNING_PATH) -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		push_error("無法讀取飛行數值：%s" % path)
		return
	thrust_accel = float(data["thrust_accel"])
	max_speed = float(data["max_speed"])
	boost_multiplier = float(data["boost_multiplier"])
	mouse_sensitivity = float(data["mouse_sensitivity"])
	turn_rate = float(data["turn_rate"])
	roll_speed = float(data["roll_speed"])
	roll_acceleration = float(data["roll_acceleration"])
	roll_damping = float(data["roll_damping"])
	level_rate = float(data["level_rate"])
	hull_level_delay = float(data["hull_level_delay"])
	hull_level_rate = float(data["hull_level_rate"])
	hull_level_limit = deg_to_rad(float(data["hull_level_max_degrees_per_second"]))
	level_tolerance = deg_to_rad(float(data["level_tolerance_degrees"]))
	bank_rate = float(data["bank_rate"])
	bank_degrees = float(data["bank_degrees"])
	assist_levels = data["assist_levels"]
	camera_settings = data["camera"]
	camera_views = data["camera_views"]
	camera_follow_speed = float(data["camera_follow_speed"])
	free_look_return_speed = float(data["free_look_return_speed"])
	free_look_pitch_limit = float(data["free_look_pitch_limit"])


## 計算下一幀的艦體局部速度。
## local_velocity：目前速度（艦體座標：x 右、y 上、-z 前）。
## thrust_input：推進輸入，每軸 -1～1。
## 有推進的軸加速；沒有推進的軸依飛行輔助的阻尼減速。
## 放開衝刺後，超出一般上限的速度會逐漸降回，不會瞬間停住。
func step_local_velocity(local_velocity: Vector3, thrust_input: Vector3, assist_index: int, boosting: bool, delta: float) -> Vector3:
	var damping: float = float(assist_levels[assist_index]["damping"])
	var multiplier: float = boost_multiplier if boosting else 1.0
	var accel: float = thrust_accel * multiplier
	var velocity: Vector3 = local_velocity
	for axis: int in 3:
		if absf(thrust_input[axis]) > 0.01:
			velocity[axis] += thrust_input[axis] * accel * delta
		else:
			velocity[axis] *= exp(-damping * delta)
	var speed_cap: float = max_speed * multiplier
	var allowed: float = maxf(speed_cap, local_velocity.length() - thrust_accel * delta)
	return velocity.limit_length(allowed)
