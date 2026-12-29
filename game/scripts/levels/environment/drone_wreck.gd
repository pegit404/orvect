extends Node3D
## 掛在 GeneratedMaze/DroneWreck，無預設子節點。接收機身零件，不建立碰撞體。
const Burst := preload("res://scripts/levels/environment/burst_particles.gd")
var _parts: Array[Node3D] = []
var _velocity: Array[Vector3] = []
var _spin: Array[Vector3] = []
var _flash: OmniLight3D = OmniLight3D.new()
var _age: float = 0.0
var _settings: Dictionary


func explode(body: Node3D, settings: Dictionary) -> void:
	_settings = settings
	global_transform = body.global_transform.orthonormalized()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	for part: Node3D in body.get_children():
		part.reparent(self, true)
		_parts.append(part)
		var scatter: Vector3 = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		var direction: Vector3 = (part.position.normalized() + scatter * 0.55).normalized()
		_velocity.append(direction * rng.randf_range(0.55, 1.0) * float(settings.speed_m_s))
		_spin.append(scatter * float(settings.spin_rad_s))
	_flash.light_color = Color(1, 0.32, 0.06)
	_flash.omni_range = 10.0
	_flash.position.z = -2.0
	add_child(_flash)
	var fire: SphereMesh = SphereMesh.new()
	fire.radial_segments = 8
	fire.rings = 4
	Burst.add(self, fire, int(settings.fire_count), 0.36, 7.0, Color(1, 0.14, 0.012))
	var spark: BoxMesh = BoxMesh.new()
	spark.size = Vector3(0.038, 0.038, 0.48)
	Burst.add(self, spark, int(settings.spark_count), 0.85, 14.0, Color(1, 0.49, 0.04))
	for child: Node in get_children():
		if child is CPUParticles3D:
			child.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			child.emission_sphere_radius = 1.4
			child.emitting = true
	var sound: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	sound.stream = preload("res://assets/audio/hull_rupture.wav")
	sound.pitch_scale = 1.35
	sound.volume_db = -6.0
	add_child(sound)
	sound.play()


func _physics_process(delta: float) -> void:
	_age += delta
	var lifetime: float = float(_settings.lifetime)
	if _age >= lifetime:
		queue_free()
		return
	_flash.light_energy = 24.0 * pow(1.0 - smoothstep(0.0, 0.42, _age), 2)
	var impulse: float = 1.0 - smoothstep(0.0, float(_settings.impulse_seconds), _age)
	var speed: float = 1.0 + impulse * float(_settings.impulse_multiplier)
	for i: int in _parts.size():
		var part: Node3D = _parts[i]
		part.position += _velocity[i] * delta * speed
		var spin: Vector3 = _spin[i]
		if not spin.is_zero_approx():
			part.rotate(spin.normalized(), spin.length() * delta)
		if _age > lifetime * 0.8:
			part.scale *= maxf(0.0, (lifetime - _age) / (lifetime - _age + delta))
