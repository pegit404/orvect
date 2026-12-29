extends Node
## 掛在 RigidBody3D（貨櫃、文明殘片）或 AnimatableBody3D（小隕石）下，不需子節點。
## 時間隨場景暫停。剛體只疊加微小速度變化，碰撞後不會回拉至出生點。

@export var drift_amplitude: Vector3 = Vector3(0.15, 0.35, 0.15)
@export var drift_speed: float = 0.6
@export var min_rotation_speed: float = 1.5
@export var max_rotation_speed: float = 6.0
@export var randomize_on_ready: bool = true

var _body: PhysicsBody3D
var _origin: Transform3D
var _time: float = 0.0
var _axis: Vector3 = Vector3.UP
var _spin: float


func _ready() -> void:
	_body = get_parent() as PhysicsBody3D
	_origin = _body.transform
	_spin = deg_to_rad(min_rotation_speed)
	if randomize_on_ready:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = hash(_origin.origin)
		_time = rng.randf() * TAU
		_axis = Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		if _axis.is_zero_approx():
			_axis = Vector3.UP
		_spin = deg_to_rad(rng.randf_range(min_rotation_speed, max_rotation_speed))
	if _body is RigidBody3D:
		var prop: RigidBody3D = _body as RigidBody3D
		prop.can_sleep = false
		prop.linear_velocity += _velocity(_time)
		prop.angular_velocity += _axis * _spin


func _velocity(t: float) -> Vector3:
	return drift_speed * drift_amplitude * Vector3(0.9 * cos(t * 0.9), -1.1 * sin(t * 1.1), 0.7 * cos(t * 0.7))


func _physics_process(delta: float) -> void:
	var previous: float = _time
	_time += delta * drift_speed
	if _body is RigidBody3D:
		var prop: RigidBody3D = _body as RigidBody3D
		# 抓取器持有物件時會暫時排除與星艦的碰撞。
		if prop.freeze or not prop.get_collision_exceptions().is_empty():
			return
		var flow: Vector3 = _velocity(_time)
		# 疊加衝量，避免用上一幀速度蓋掉同一物理步的碰撞衝量。
		var change: Vector3 = flow - _velocity(previous) + flow * prop.linear_damp * delta
		prop.apply_central_impulse(change * prop.mass)
		var inverse_inertia: Basis = prop.get_inverse_inertia_tensor()
		if not is_zero_approx(inverse_inertia.determinant()):
			prop.apply_torque_impulse(inverse_inertia.inverse() * _axis * _spin * prop.angular_damp * delta)
	else:
		var offset: Vector3 = drift_amplitude * Vector3(sin(_time * 0.9), cos(_time * 1.1), sin(_time * 0.7))
		var spin: Basis = _body.basis.rotated(_axis, _spin * delta).orthonormalized()
		_body.transform = Transform3D(spin, _origin.origin + offset)
