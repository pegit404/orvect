extends Node3D
## 玩家星艦：鍵盤推進、滑鼠轉向、Q/E 滾轉、Shift 衝刺、B 切換三級飛行輔助。
## 外型是暫時的幾何示意，之後換成正式模型。
## 尚未加入：戰鬥、技能、能量（衝刺目前不消耗能量）、碰撞。

const FlightModel := preload("res://scripts/core/flight_model.gd")

var model: FlightModel = FlightModel.new()
var velocity: Vector3 = Vector3.ZERO
var assist_index: int = 0


func _ready() -> void:
	_build_placeholder_mesh()


func _physics_process(delta: float) -> void:
	var thrust := Vector3(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_down", "move_up"),
		Input.get_axis("move_forward", "move_back")
	)
	var roll_input: float = Input.get_axis("roll_left", "roll_right")
	rotate_object_local(Vector3.FORWARD, roll_input * model.roll_speed * delta)

	var local_velocity: Vector3 = global_basis.inverse() * velocity
	local_velocity = model.step_local_velocity(local_velocity, thrust, assist_index, Input.is_action_pressed("boost"), delta)
	velocity = global_basis * local_velocity
	global_position += velocity * delta
	transform = transform.orthonormalized()


func _unhandled_input(event: InputEvent) -> void:
	var mouse_captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and mouse_captured and not Input.is_action_pressed("free_look"):
		var motion := event as InputEventMouseMotion
		rotate_object_local(Vector3.UP, -motion.relative.x * model.mouse_sensitivity)
		rotate_object_local(Vector3.RIGHT, -motion.relative.y * model.mouse_sensitivity)
	elif event.is_action_pressed("assist_toggle"):
		assist_index = (assist_index + 1) % model.assist_levels.size()


func current_speed() -> float:
	return velocity.length()


func assist_name() -> String:
	return str(model.assist_levels[assist_index]["name"])


## 暫時外型：機身、機翼、機首、引擎光。機首朝 -Z（前方）。
func _build_placeholder_mesh() -> void:
	_add_box(Vector3(1.2, 0.5, 3.0), Vector3.ZERO, Color("#c9d6e8"), false)
	_add_box(Vector3(0.6, 0.3, 0.9), Vector3(0.0, 0.0, -1.9), Color("#c9d6e8"), false)
	_add_box(Vector3(4.0, 0.12, 1.2), Vector3(0.0, 0.0, 0.4), Color("#5fe0c0"), false)
	_add_box(Vector3(0.7, 0.32, 0.3), Vector3(0.0, 0.0, 1.6), Color("#f39559"), true)


func _add_box(size: Vector3, offset: Vector3, color: Color, glow: bool) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	if glow:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 3.0
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = offset
	add_child(instance)
