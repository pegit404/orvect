class_name CameraRig
extends Node3D
## 第三人稱追蹤攝影機。掛載於 Node3D，父節點為 Ship。必要子節點：SpringArm3D/Camera3D。
## V 切換遠近視角；按住 Alt 用滑鼠自由環視（星艦方向不變），放開後鏡頭回正。

const FlightModel := preload("res://scripts/core/flight_model.gd")

@onready var arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D

var ship: Ship
var model: FlightModel
var view_index: int = 0

var _look: Vector2 = Vector2.ZERO
var _height: float = 0.0


func _ready() -> void:
	top_level = true


func configure(target: Ship, flight_model: FlightModel) -> void:
	ship = target
	model = flight_model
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


func follow(delta: float) -> void:
	if not Input.is_action_pressed("free_look"):
		var back: float = 1.0 - exp(-model.free_look_return_speed * delta)
		_look.x = lerp_angle(_look.x, 0.0, back)
		_look.y = lerp_angle(_look.y, 0.0, back)
	_place(1.0 - exp(-model.camera_follow_speed * delta))


func snap() -> void:
	_look = Vector2.ZERO
	_place(1.0)
	reset_physics_interpolation()


func _place(weight: float) -> void:
	var view: Dictionary = model.camera_views[view_index]
	arm.spring_length = lerpf(arm.spring_length, float(view["distance"]), weight)
	camera.rotation.x = lerp_angle(camera.rotation.x, float(view["tilt"]), weight)
	_height = lerpf(_height, float(view["height"]), weight)
	var orbit: Quaternion = Quaternion(Vector3.UP, _look.x) * Quaternion(Vector3.RIGHT, _look.y)
	global_basis = Basis((ship.aim * orbit).normalized())
	global_position = global_position.lerp(ship.global_position + global_basis.y * _height, weight)
