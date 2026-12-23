class_name Ship
extends CharacterBody3D
## 玩家星艦：鍵盤推進、滑鼠轉向、Q/E 滾轉、Shift 衝刺、B 切換三級飛行輔助。
## 掛載於 CharacterBody3D（motion_mode = Floating）。
## 必要子節點：CollisionShape3D、Visual (Node3D)、StateMachine、Hull、BoostEnergy、CameraRig、Interactor。
## 飛行手感由 scripts/core/flight_model.gd 計算，數值在 data/ 的 JSON。

signal hull_impacted(strength: float)

const FlightModel := preload("res://scripts/core/flight_model.gd")
const FleetVisual := preload("res://scripts/ships/fleet_visual.gd")
const ShipStats := preload("res://scripts/core/ship_stats.gd")

@onready var visual: Node3D = $Visual
@onready var fleet_visual: FleetVisual = $Visual/ShipModel
@onready var states: ShipStateMachine = $StateMachine
@onready var hull: Hull = $Hull
@onready var energy: BoostEnergy = $BoostEnergy
@onready var camera_rig: CameraRig = $CameraRig
@onready var interactor: Interactor = $Interactor

var model: FlightModel = FlightModel.new()
var stats: ShipStats = ShipStats.new()
var assist_index: int = 0
var move_input: Vector3 = Vector3.ZERO
var boost_held: bool = false
## 滑鼠與滾轉決定的目標方向，星艦再平滑追上。使用四元數，沒有俯仰死角。
var aim: Quaternion = Quaternion.IDENTITY

var _spawn: Transform3D
var _impact_left: float = 0.0
var _respawn_left: float = 0.0


func _ready() -> void:
	_spawn = global_transform
	aim = global_basis.get_rotation_quaternion()
	hull.configure(stats.hull)
	energy.configure(stats.boost_energy)
	interactor.configure(stats.interaction)
	states.setup(self)
	hull.depleted.connect(_on_hull_depleted)
	camera_rig.configure(self, model)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("assist_toggle"):
		assist_index = (assist_index + 1) % model.assist_levels.size()
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
			and not Input.is_action_pressed("free_look"):
		steer((event as InputEventMouseMotion).screen_relative * (Preferences.sensitivity / 100.0))


func _physics_process(delta: float) -> void:
	_impact_left = maxf(_impact_left - delta, 0.0)
	if is_operable():
		_read_input(delta)
	elif _respawn_left > 0.0:
		_respawn_left -= delta
		if _respawn_left <= 0.0:
			reset_ship()
	states.physics_update(delta)
	camera_rig.follow(delta)


func is_operable() -> bool:
	return not states.is_in(&"Disabled")


func current_speed() -> float:
	return velocity.length()


func assist_name() -> String:
	return str(model.assist_levels[assist_index]["name"])


## 滑鼠位移轉為俯仰與偏航，以目前艦體方向為準。
func steer(motion: Vector2) -> void:
	if not is_operable():
		return
	var turn: Vector2 = -motion * model.mouse_sensitivity
	aim = (aim * Quaternion(Vector3.UP, turn.x) * Quaternion(Vector3.RIGHT, turn.y)).normalized()


## 由狀態呼叫：轉向、推進、處理碰撞。
func fly(boosting: bool, delta: float) -> void:
	var current: Quaternion = global_basis.get_rotation_quaternion()
	global_basis = Basis(current.slerp(aim, 1.0 - exp(-model.turn_rate * delta)).normalized())
	# 失效時改用第一級輔助，讓船自然停下。
	var assist: int = assist_index if is_operable() else 0
	var local_velocity: Vector3 = global_basis.inverse() * velocity
	velocity = global_basis * model.step_local_velocity(local_velocity, move_input, assist, boosting, delta)
	# 只讓後方主引擎反映前向推力；側移、倒車與慣性滑行不假裝主引擎加速。
	var forward_thrust: float = maxf(-move_input.z, 0.0)
	var multiplier: float = model.boost_multiplier if boosting else 1.0
	fleet_visual.update_thrust(forward_thrust * multiplier / maxf(model.boost_multiplier, 1.0), is_operable(), delta)
	var bank: float = -move_input.x * deg_to_rad(model.bank_degrees)
	visual.rotation.z = lerp_angle(visual.rotation.z, bank, 1.0 - exp(-6.0 * delta))
	var incoming: Vector3 = velocity
	move_and_slide()
	_handle_collisions(incoming)


func reset_ship() -> void:
	global_transform = _spawn
	aim = global_basis.get_rotation_quaternion()
	velocity = Vector3.ZERO
	visual.rotation = Vector3.ZERO
	fleet_visual.reset_thrust()
	_respawn_left = 0.0
	hull.restore()
	energy.restore()
	camera_rig.snap()
	reset_physics_interpolation()
	states.change_state(&"Cruise")


func _read_input(delta: float) -> void:
	move_input = Vector3(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_down", "move_up"),
		Input.get_axis("move_forward", "move_back")
	).limit_length(1.0)
	boost_held = Input.is_action_pressed("boost")
	var roll: float = Input.get_axis("roll_left", "roll_right") * model.roll_speed * delta
	aim = (aim * Quaternion(Vector3.FORWARD, roll)).normalized()


func _handle_collisions(incoming: Vector3) -> void:
	var strongest: float = 0.0
	for index: int in range(get_slide_collision_count()):
		var collision: KinematicCollision3D = get_slide_collision(index)
		var normal: Vector3 = collision.get_normal()
		var strength: float = maxf(-incoming.dot(normal), 0.0)
		var prop: RigidBody3D = collision.get_collider() as RigidBody3D
		if prop != null:
			# 可推動的物件不造成船體傷害。
			prop.apply_impulse(-normal * strength * float(stats.interaction["prop_push"]) * prop.mass,
				collision.get_position() - prop.global_position)
		else:
			strongest = maxf(strongest, strength)
			# 正面撞擊時引擎會保留原速度，這裡移除朝向障礙物的分量。
			velocity -= normal * minf(velocity.dot(normal), 0.0)
	var threshold: float = float(stats.hull["impact_threshold"])
	if strongest > threshold and _impact_left <= 0.0:
		_impact_left = float(stats.hull["impact_cooldown"])
		hull_impacted.emit(strongest)
		hull.take_damage((strongest - threshold) * float(stats.hull["damage_per_speed"]))


func _on_hull_depleted() -> void:
	interactor.drop()
	states.change_state(&"Disabled")
	_respawn_left = float(stats.hull["respawn_delay"])
