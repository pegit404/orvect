extends RefCounted
## 共用爆炸粒子工廠，不掛載節點。由呼叫端提供 Node3D 容器並決定觸發時機。


static func add(parent: Node3D, mesh: PrimitiveMesh, count: int, duration: float, speed: float, tint: Color) -> void:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = tint
	if tint.r == 1.0:
		mat.emission_enabled = true
		mat.emission = tint
		mat.emission_energy_multiplier = 5.0
	else:
		mat.metallic = 0.8
		mat.roughness = 0.36
	mesh.material = mat
	var pieces: CPUParticles3D = CPUParticles3D.new()
	pieces.emitting = false
	pieces.one_shot = true
	pieces.explosiveness = 1.0
	pieces.amount = count
	pieces.lifetime = duration
	pieces.gravity = Vector3.ZERO
	pieces.spread = 180.0
	pieces.initial_velocity_min = speed * 0.3
	pieces.initial_velocity_max = speed
	pieces.angular_velocity_min = -420
	pieces.angular_velocity_max = 420
	pieces.particle_flag_rotate_y = true
	pieces.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shrink: Curve = Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	pieces.scale_amount_curve = shrink
	pieces.mesh = mesh
	parent.add_child(pieces)
