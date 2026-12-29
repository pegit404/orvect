class_name CameraRig
extends Node3D
## 第三人稱追蹤攝影機。掛載於 Node3D，父節點為 Ship。必要子節點：SpringArm3D/Camera3D。
## V 切換遠近視角；按住 Alt 用滑鼠自由環視（星艦方向不變），放開後鏡頭回正。

const RollController := preload("res://scripts/core/ship_roll_controller.gd")
const FlightModel := preload("res://scripts/core/flight_model.gd")

@onready var arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D

var ship: Ship
var model: FlightModel
var view_index: int = 0

var _stable_time: float = 0.0
var _idle: float = 0.0
var _horizon: float = 0.0
var _look: Vector2 = Vector2.ZERO
var _settings: Dictionary
var _follow_position: Vector3


func _ready() -> void:
	top_level = true


func configure(target: Ship, flight_model: FlightModel) -> void:
	ship = target
	model = flight_model
	_settings = model.camera_settings
	arm.add_excluded_object(ship.get_rid())
	arm.collision_mask = ship.collision_mask if _settings.prevent_wall_clipping else 0
	# 球形掃掠讓斜牆、天花板與鏡頭側邊也保有安全距離。
	var clearance: SphereShape3D = SphereShape3D.new()
	clearance.radius = float(_settings.wall_margin)
	arm.shape = clearance
	arm.margin = 0.0
	snap()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("view_toggle"):
		view_index = (view_index + 1) % model.camera_views.size()
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
			and Input.is_action_pressed("free_look"):
		look_around((event as InputEventMouseMotion).screen_relative * (Preferences.sensitivity / 100.0))


func look_around(motion: Vector2) -> void:
	_look.x = wrapf(_look.x - motion.x * model.mouse_sensitivity, -PI, PI)
	_look.y = clampf(_look.y - motion.y * model.mouse_sensitivity, -model.free_look_pitch_limit, model.free_look_pitch_limit)


func view_name() -> String:
	return str(model.camera_views[view_index]["name"])


## 以實際鏡頭姿態判定是否已水平，避免跟隨阻尼未結束就轉動艦體。
func hull_level_target() -> float:
	if _stable_time < model.hull_level_delay or _idle < float(_settings.level_delay) or Input.is_action_pressed("free_look"):
		return NAN
	return RollController.level_angle(Basis(ship.aim), ship.level_reference())


## 滑鼠開始轉向時暫停校準。
func steering_frame() -> Quaternion:
	_idle = 0.0
	return Quaternion(Vector3.FORWARD, _horizon)


func _level_camera(delta: float) -> void:
	if Input.is_action_pressed("free_look") or Input.is_action_pressed("roll_left") or Input.is_action_pressed("roll_right"):
		_idle = 0.0
		return
	_idle += delta
	if _idle < float(_settings.level_delay):
		_stable_time = 0.0
		return
	var heading: Basis = Basis(ship.aim)
	var target: float = RollController.level_angle(heading, ship.level_reference())
	var horizontal: Basis = heading * Basis(Vector3.FORWARD, target)
	if global_basis.y.angle_to(horizontal.y) < model.level_tolerance and global_basis.z.angle_to(heading.z) < model.level_tolerance:
		_stable_time += delta
	else:
		_stable_time = 0.0
	var error: float = angle_difference(_horizon, target)
	var limit: float = deg_to_rad(float(_settings.level_max_degrees_per_second)) * delta
	var step: float = error * (1.0 - exp(-float(_settings.level_speed) * delta))
	_horizon = target if absf(error) < 0.0001 else wrapf(_horizon + clampf(step, -limit, limit), -PI, PI)


func follow(delta: float) -> void:
	_level_camera(delta)
	if not Input.is_action_pressed("free_look"):
		var back: float = 1.0 - exp(-model.free_look_return_speed * delta)
		_look.x = lerp_angle(_look.x, 0.0, back)
		_look.y = lerp_angle(_look.y, 0.0, back)
	_place(1.0 - exp(-model.camera_follow_speed * delta),
		1.0 - exp(-float(_settings.rotation_speed) * delta),
		1.0 - exp(-float(_settings.fov_speed) * delta))


func snap() -> void:
	_stable_time = 0.0
	_idle = 0.0
	_horizon = 0.0
	_look = Vector2.ZERO
	_place(1.0, 1.0, 1.0)
	reset_physics_interpolation()


func _place(move_weight: float, turn_weight: float, fov_weight: float) -> void:
	var view: Dictionary = model.camera_views[view_index]
	var orbit: Quaternion = Quaternion(Vector3.UP, _look.x) * Quaternion(Vector3.RIGHT, _look.y)
	# 航向與翻滾分開。預設保持鏡頭固定，環視也不受機體側翻影響。
	var roll: float = ship.roll.angle
	var ratio: float = clampf(float(_settings.roll_follow_ratio), 0.0, 1.0)
	var lean: float = atan2(ratio * sin(roll), 1.0 - ratio + ratio * cos(roll))
	var target: Quaternion = (ship.aim * Quaternion(Vector3.FORWARD, _horizon + lean) * orbit).normalized()
	var rotation_now: Quaternion = global_basis.get_rotation_quaternion()
	# 微小角差直接收斂，避免靜止時仍有浮點漂移。
	var aligned: bool = absf(rotation_now.dot(target)) >= 0.9999999
	global_basis = Basis(target if aligned else rotation_now.slerp(target, turn_weight).normalized())
	global_position = ship.global_position

	# 從船心到斜上方的完整路徑由彈簧臂檢查，包含位置阻尼造成的側向偏移。
	var desired: Vector3 = global_position + global_basis * Vector3(0, float(view.height), float(view.distance))
	_follow_position = _follow_position.lerp(desired, move_weight)
	if _follow_position.distance_squared_to(desired) < 0.000001:
		_follow_position = desired
	var offset: Vector3 = _follow_position - global_position
	if offset.length_squared() < 0.0001:
		offset = global_basis.z * 0.01
	var up: Vector3 = global_basis.y
	if absf(offset.normalized().dot(up)) > 0.99:
		up = global_basis.x
	arm.global_basis = Basis.looking_at(-offset, up)
	arm.spring_length = offset.length()
	var speed_ratio: float = clampf(ship.current_speed() / float(_settings.fov_max_speed), 0.0, 1.0)
	var target_fov: float = lerpf(float(_settings.base_fov), float(_settings.boost_fov), speed_ratio)
	camera.fov = lerpf(camera.fov, target_fov, fov_weight)
	var look_point: Vector3 = global_position - global_basis.z * float(_settings.look_ahead)
	var distance: float = arm.spring_length if move_weight == 1.0 else clampf(arm.get_hit_length(), 0.0, arm.spring_length)
	var sight: Vector3 = look_point - (global_position + offset.normalized() * distance)
	if sight.length_squared() > 0.0001 and absf(sight.normalized().dot(global_basis.y)) < 0.999:
		camera.global_basis = Basis.looking_at(sight, global_basis.y)
