class_name Ship
extends CharacterBody3D
## 玩家星艦：鍵盤推進、滑鼠轉向、Q/E 滾轉、Shift 衝刺、B 切換三級飛行輔助。
## 掛載於 CharacterBody3D（motion_mode = Floating）。
## 必要子節點：CollisionShape3D、PortHull、StarboardHull（皆為 CollisionShape3D）、Visual 與 Visual/RollJets (Node3D)、Searchlight (SpotLight3D)、StateMachine、Hull、BoostEnergy、CameraRig、Interactor。
## 飛行手感由 scripts/core/flight_model.gd 計算，數值在 data/ 的 JSON。

signal flight_reset
signal hull_impacted(strength: float)

const RollController := preload("res://scripts/core/ship_roll_controller.gd")
const RollJets := preload("res://scripts/ships/roll_jets.gd")
const FlightModel := preload("res://scripts/core/flight_model.gd")
const FleetVisual := preload("res://scripts/ships/fleet_visual.gd")
const ShipStats := preload("res://scripts/core/ship_stats.gd")

@onready var searchlight: SpotLight3D = $Searchlight
## 取折疊模型實體頂點的凸包近似，分開兩側引擎，排除尾焰與發光環。
@onready var jets: RollJets = $Visual/RollJets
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
## 航向供鏡頭與艦體共用，Q/E 的滾轉只套用於艦體及其碰撞體。
var aim: Quaternion = Quaternion.IDENTITY

var roll: RollController = RollController.new()
var maze_frame: Transform3D = Transform3D.IDENTITY
var maze_half_size: Vector3 = Vector3.ZERO
var _searchlight_enabled: bool = true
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
	if event.is_action_pressed("searchlight_toggle") and is_operable():
		_searchlight_enabled = not _searchlight_enabled
		searchlight.visible = _searchlight_enabled
	elif event.is_action_pressed("auto_level") and is_operable():
		roll.level(level_reference())
	elif event.is_action_pressed("assist_toggle"):
		assist_index = (assist_index + 1) % model.assist_levels.size()
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
			and not Input.is_action_pressed("free_look"):
		steer((event as InputEventMouseMotion).screen_relative * (Preferences.sensitivity / 100.0))


func _physics_process(delta: float) -> void:
	_impact_left = maxf(_impact_left - delta, 0.0)
	if is_operable():
		_read_input()
	elif _respawn_left > 0.0:
		_respawn_left -= delta
		if _respawn_left <= 0.0:
			reset_ship()
	states.physics_update(delta)
	camera_rig.follow(delta)


## 鏡頭與手動艦體校準共用同一水平面。
func level_reference() -> Basis:
	var local: Vector3 = (maze_frame.affine_inverse() * global_position).abs()
	var inside: bool = local.x < maze_half_size.x and local.y < maze_half_size.y and local.z < maze_half_size.z
	return maze_frame.basis if inside else Basis.IDENTITY


func is_operable() -> bool:
	return not states.is_in(&"Disabled")


func current_speed() -> float:
	return velocity.length()


func assist_name() -> String:
	return str(model.assist_levels[assist_index]["name"])


## 依鏡頭校準後的水平軸轉向，保留艦體原本的翻滾姿態。
func steer(motion: Vector2) -> void:
	if not is_operable():
		return
	var turn: Vector2 = -motion * model.mouse_sensitivity
	var frame: Quaternion = camera_rig.steering_frame()
	var change: Quaternion = Quaternion(Vector3.UP, turn.x) * Quaternion(Vector3.RIGHT, turn.y)
	aim = (aim * frame * change * frame.inverse()).normalized()


## 由狀態呼叫：轉向、推進、處理碰撞。
func fly(boosting: bool, delta: float) -> void:
	# 先移除上一步的滾轉，只平滑航向，避免轉向阻尼重複套用到滾轉。
	var current: Quaternion = (global_basis.get_rotation_quaternion() * Quaternion(Vector3.FORWARD, -roll.angle)).normalized()
	var heading: Basis = Basis(current.slerp(aim, 1.0 - exp(-model.turn_rate * delta)).normalized())
	if is_operable():
		roll.step(heading, Input.get_axis("roll_left", "roll_right"), model, delta, camera_rig.hull_level_target())
	global_basis = (heading * Basis(Vector3.FORWARD, roll.angle)).orthonormalized()
	jets.apply_thrust(roll.thrust)
	# 失效時改用第一級輔助，讓船自然停下。
	var assist: int = assist_index if is_operable() else 0
	var local_velocity: Vector3 = global_basis.inverse() * velocity
	velocity = global_basis * model.step_local_velocity(local_velocity, move_input, assist, boosting, delta)
	# 只讓後方主引擎反映前向推力；側移、倒車與慣性滑行不假裝主引擎加速。
	var forward_thrust: float = maxf(-move_input.z, 0.0)
	var multiplier: float = model.boost_multiplier if boosting else 1.0
	fleet_visual.update_thrust(forward_thrust * multiplier / maxf(model.boost_multiplier, 1.0), is_operable(), delta)
	var yaw: float = -heading.x.dot(Basis(aim).z)
	var bank: float = -clampf(move_input.x + yaw, -1.0, 1.0) * deg_to_rad(model.bank_degrees)
	_set_bank(lerp_angle(visual.rotation.z, bank, 1.0 - exp(-model.bank_rate * delta)))
	var incoming: Vector3 = velocity
	move_and_slide()
	_handle_collisions(incoming)


func _set_bank(angle: float) -> void:
	visual.rotation.z = angle


## Ship/PlasmaFeedback（AudioStreamPlayer3D）在重置時也清除音效與後座位移。
func reset_ship() -> void:
	flight_reset.emit()
	$PlasmaFeedback.reset()
	global_transform = _spawn
	roll.stop()
	roll.angle = 0.0
	jets.apply_thrust(0.0)
	aim = global_basis.get_rotation_quaternion()
	velocity = Vector3.ZERO
	_set_bank(0.0)
	fleet_visual.reset_thrust()
	searchlight.visible = _searchlight_enabled
	_respawn_left = 0.0
	hull.restore()
	energy.restore()
	camera_rig.snap()
	reset_physics_interpolation()
	states.change_state(&"Cruise")


func _read_input() -> void:
	move_input = Vector3(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_down", "move_up"),
		Input.get_axis("move_forward", "move_back")
	).limit_length(1.0)
	boost_held = Input.is_action_pressed("boost")


func _handle_collisions(incoming: Vector3) -> void:
	var strongest: float = 0.0
	var damage: float = 0.0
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
			var wall: Node = collision.get_collider() as Node
			var maze: bool = wall != null and wall.is_in_group(&"maze_walls")
			var threshold: float = stats.hull["maze_impact_threshold" if maze else "impact_threshold"]
			var multiplier: float = stats.hull["maze_damage_per_speed" if maze else "damage_per_speed"]
			var hit: float = (strength - threshold) * multiplier
			if hit > damage:
				strongest = strength
				damage = hit
			# 正面撞擊時引擎會保留原速度，這裡移除朝向障礙物的分量。
			velocity -= normal * minf(velocity.dot(normal), 0.0)
	if damage > 0.0 and _impact_left <= 0.0:
		_impact_left = float(stats.hull["impact_cooldown"])
		hull_impacted.emit(strongest)
		hull.take_damage(damage)


func _on_hull_depleted() -> void:
	roll.stop()
	jets.apply_thrust(0.0)
	searchlight.hide()
	interactor.drop()
	states.change_state(&"Disabled")
	_respawn_left = float(stats.hull["respawn_delay"])
