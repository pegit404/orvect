class_name CameraRig
extends Node3D
# 掛載於 Node3D。必要子節點：SpringArm3D/Camera3D。
# 滑鼠決定瞄準方向，星艦再平滑追上。按住 free_look 時只轉動相機。

@export_range(0.0005, 0.01, 0.0001) var mouse_sensitivity: float = 0.0022
@export var invert_y: bool = false
@export var pitch_limit_degrees: float = 80.0
@export var follow_rate: float = 12.0
@export var recenter_rate: float = 8.0
@export var height: float = 1.8

@onready var arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D

var _aim: Vector2 = Vector2.ZERO
var _look: Vector2 = Vector2.ZERO


func _ready() -> void:
	top_level = true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.is_pressed():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		apply_look((event as InputEventMouseMotion).screen_relative, Input.is_action_pressed("free_look"))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func apply_look(motion: Vector2, free_look: bool) -> void:
	var step: Vector2 = -motion * mouse_sensitivity
	if invert_y:
		step.y = -step.y
	var limit: float = deg_to_rad(pitch_limit_degrees)
	if free_look:
		_look.x = wrapf(_look.x + step.x, -PI, PI)
		_look.y = clampf(_look.y + step.y, -limit, limit)
	else:
		_aim.x = wrapf(_aim.x + step.x, -PI, PI)
		_aim.y = clampf(_aim.y + step.y, -limit, limit)


# 每次由兩個角度重新組成四元數，滾轉角永遠為零。
func get_aim() -> Quaternion:
	return _to_quaternion(_aim)


func follow(target: Node3D, delta: float) -> void:
	if not Input.is_action_pressed("free_look"):
		var weight: float = 1.0 - exp(-recenter_rate * delta)
		_look.x = lerp_angle(_look.x, 0.0, weight)
		_look.y = lerp_angle(_look.y, 0.0, weight)
	var goal: Vector3 = target.global_position + target.global_basis.y * height
	global_position = global_position.lerp(goal, 1.0 - exp(-follow_rate * delta))
	global_basis = Basis(get_aim() * _to_quaternion(_look))


func snap_to(target: Node3D) -> void:
	var forward: Vector3 = -target.global_basis.z
	_aim = Vector2(atan2(-forward.x, -forward.z), asin(clampf(forward.y, -1.0, 1.0)))
	_look = Vector2.ZERO
	global_position = target.global_position + target.global_basis.y * height
	global_basis = Basis(get_aim())
	reset_physics_interpolation()


func _to_quaternion(angles: Vector2) -> Quaternion:
	return Quaternion(Vector3.UP, angles.x) * Quaternion(Vector3.RIGHT, angles.y)
