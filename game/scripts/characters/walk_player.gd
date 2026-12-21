extends CharacterBody3D
# Player requires CollisionShape3D, Visual and Follow/SpringArm3D/Camera3D.

@export var speed: float = 5.0
@export var acceleration: float = 24.0
@export var turn_rate: float = 14.0
@export var follow_rate: float = 8.0

@onready var visual: Node3D = $Visual
@onready var follow: Node3D = $Follow
@onready var arm: SpringArm3D = $Follow/SpringArm3D
@onready var gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity"))

var offset: Vector3
var spawn: Vector3

func _ready() -> void:
	spawn = global_position
	offset = follow.global_position - spawn
	follow.top_level = true
	arm.add_excluded_object(get_rid())
	reset_player()

func reset_player() -> void:
	global_position = spawn
	velocity = Vector3.ZERO
	follow.global_position = spawn + offset
	visual.rotation.y = 0.0

func _physics_process(delta: float) -> void:
	var axis: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction: Vector3 = follow.global_basis * Vector3(axis.x, 0.0, axis.y)
	var planar: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	planar = planar.move_toward(direction * speed, acceleration * delta)
	velocity.x = planar.x
	velocity.z = planar.z
	velocity.y -= gravity * delta
	if not direction.is_zero_approx():
		var yaw: float = atan2(-direction.x, -direction.z)
		visual.rotation.y = lerp_angle(visual.rotation.y, yaw, 1.0 - exp(-turn_rate * delta))
	move_and_slide()
	if global_position.y < -6.0:
		reset_player()
	follow.global_position = follow.global_position.lerp(global_position + offset, 1.0 - exp(-follow_rate * delta))
