extends RefCounted
## 艦體局部翻滾。只計算相對航向的角度，不改變艦首與攝影機方向。

const FlightModel := preload("res://scripts/core/flight_model.gd")

var angle: float = 0.0
var speed: float = 0.0
var leveling: bool = false
var thrust: float = 0.0
var _reference: Basis = Basis.IDENTITY


func level(reference: Basis) -> void:
	_reference = reference
	leveling = true
	speed = 0.0


func stop() -> void:
	speed = 0.0
	thrust = 0.0
	leveling = false


## 鏡頭和艦體共用同一回正角度，垂直井內沿縱軸校準。
static func level_angle(heading: Basis, reference: Basis) -> float:
	var forward: Vector3 = -heading.z
	var up: Vector3 = reference.y.slide(forward)
	if up.length_squared() < 0.0001:
		up = reference.z.slide(forward) * signf(forward.dot(reference.y))
	return heading.y.signed_angle_to(up.normalized(), forward)


## 僅於鏡頭穩定後傳入目標。緩慢校準不累積手動翻滾的慣性。
func step(heading: Basis, axis: float, model: FlightModel, delta: float, camera_target: float = NAN) -> void:
	if not is_zero_approx(axis):
		leveling = false
	var previous: float = speed
	var following: bool = is_finite(camera_target) and is_zero_approx(axis) and is_zero_approx(speed)
	if leveling or following:
		var target: float = level_angle(heading, _reference) if leveling else camera_target
		var error: float = angle_difference(angle, target)
		var limit: float = (model.roll_speed if leveling else model.hull_level_limit) * delta
		var rate: float = model.level_rate if leveling else model.hull_level_rate
		var change: float = clampf(error * (1.0 - exp(-rate * delta)), -limit, limit)
		speed = change / delta if leveling else 0.0
		angle = wrapf(angle + change, -PI, PI)
		var tolerance: float = model.level_tolerance if leveling else 0.0001
		if absf(error) <= tolerance:
			angle = target
			stop()
			return
	else:
		var rate: float = model.roll_damping if is_zero_approx(axis) else model.roll_acceleration
		speed = move_toward(speed, axis * model.roll_speed, rate * delta)
		angle = wrapf(angle + (previous + speed) * 0.5 * delta, -PI, PI)
	thrust = clampf((speed - previous) / (model.roll_acceleration * delta), -1.0, 1.0)
