class_name Ship
extends CharacterBody3D
# 掛載於 CharacterBody3D（motion_mode = Floating）。
# 必要子節點：CollisionShape3D、Visual (Node3D)、FlightMovement、StateMachine、
# Hull、BoostEnergy、CameraRig、Interactor。

signal hull_impacted(strength: float)

@export var turn_rate: float = 7.0
@export var bank_degrees: float = 22.0
@export var impact_threshold: float = 12.0
@export var damage_per_speed: float = 1.5
@export var impact_cooldown: float = 0.4
@export var prop_push: float = 0.6
@export var respawn_delay: float = 1.2

@onready var visual: Node3D = $Visual
@onready var movement: FlightMovement = $FlightMovement
@onready var states: ShipStateMachine = $StateMachine
@onready var hull: Hull = $Hull
@onready var energy: BoostEnergy = $BoostEnergy
@onready var camera_rig: CameraRig = $CameraRig
@onready var interactor: Interactor = $Interactor

var move_input: Vector3 = Vector3.ZERO
var boost_held: bool = false

var _spawn: Transform3D
var _impact_left: float = 0.0
var _respawn_left: float = 0.0


func _ready() -> void:
	_spawn = global_transform
	states.setup(self)
	hull.depleted.connect(_on_hull_depleted)
	camera_rig.snap_to(self)


func _physics_process(delta: float) -> void:
	_impact_left = maxf(_impact_left - delta, 0.0)
	if states.is_in(&"Disabled"):
		if _respawn_left > 0.0:
			_respawn_left -= delta
			if _respawn_left <= 0.0:
				reset_ship()
	else:
		_read_input()
	states.physics_update(delta)
	camera_rig.follow(self, delta)


func is_operable() -> bool:
	return not states.is_in(&"Disabled")


# 由狀態呼叫：轉向、移動、處理碰撞。
func fly(boosting: bool, delta: float) -> void:
	if is_operable():
		var current: Quaternion = global_basis.get_rotation_quaternion()
		var weight: float = 1.0 - exp(-turn_rate * delta)
		global_basis = Basis(current.slerp(camera_rig.get_aim(), weight).normalized())
	velocity = movement.next_velocity(velocity, move_input, global_basis, boosting, delta)
	var bank: float = -move_input.x * deg_to_rad(bank_degrees)
	visual.rotation.z = lerp_angle(visual.rotation.z, bank, 1.0 - exp(-6.0 * delta))
	var incoming: Vector3 = velocity
	move_and_slide()
	_handle_collisions(incoming)


func reset_ship() -> void:
	global_transform = _spawn
	velocity = Vector3.ZERO
	visual.rotation = Vector3.ZERO
	_respawn_left = 0.0
	hull.restore()
	energy.restore()
	camera_rig.snap_to(self)
	reset_physics_interpolation()
	states.change_state(&"Cruise")


func _read_input() -> void:
	var planar: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	move_input = Vector3(planar.x, Input.get_axis("move_down", "move_up"), planar.y).limit_length(1.0)
	boost_held = Input.is_action_pressed("boost")


func _handle_collisions(incoming: Vector3) -> void:
	var strongest: float = 0.0
	for index: int in range(get_slide_collision_count()):
		var collision: KinematicCollision3D = get_slide_collision(index)
		var strength: float = maxf(-incoming.dot(collision.get_normal()), 0.0)
		var prop: RigidBody3D = collision.get_collider() as RigidBody3D
		if prop != null:
			# 可推動的物件不造成船體傷害。
			prop.apply_impulse(-collision.get_normal() * strength * prop_push * prop.mass,
				collision.get_position() - prop.global_position)
		else:
			strongest = maxf(strongest, strength)
			# 正面撞擊時引擎會保留原速度，這裡移除朝向障礙物的分量。
			velocity -= collision.get_normal() * minf(velocity.dot(collision.get_normal()), 0.0)
	if strongest > impact_threshold and _impact_left <= 0.0:
		_impact_left = impact_cooldown
		hull_impacted.emit(strongest)
		hull.take_damage((strongest - impact_threshold) * damage_per_speed)


func _on_hull_depleted() -> void:
	interactor.drop()
	states.change_state(&"Disabled")
	_respawn_left = respawn_delay
