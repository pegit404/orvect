extends RefCounted
## 由 FlightTest/Laser（Node3D）呼叫，無預設子節點。兩張貼圖共用，熱度由各貼花控制。
const FALLBACK: Shader = preload("res://assets/shaders/laser_scorch.gdshader")
var _soot: ImageTexture
var _embers: ImageTexture
var _settings: Dictionary


func _init(settings: Dictionary) -> void:
	_settings = settings
	var size: int = 128
	var soot: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var embers: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.frequency = 0.105
	for y: int in size:
		for x: int in size:
			var uv: Vector2 = Vector2(x, y) / float(size - 1) * 2.0 - Vector2.ONE
			var grain: float = noise.get_noise_2d(x, y)
			var radius: float = uv.length() + grain * 0.17
			var alpha: float = 1.0 - smoothstep(0.52, 0.96, radius)
			var cracks: float = 1.0 - smoothstep(0.0, 0.09, absf(grain))
			var magma: float = 1.0 - smoothstep(0.12, 0.62, radius)
			var heat: float = maxf(magma, cracks * alpha * 0.8)
			soot.set_pixel(x, y, Color(0.047, 0.032, 0.035, alpha))
			embers.set_pixel(x, y, Color(heat, heat * (0.22 + 0.48 * magma), heat * 0.14))
	soot.generate_mipmaps()
	embers.generate_mipmaps()
	_soot = ImageTexture.create_from_image(soot)
	_embers = ImageTexture.create_from_image(embers)


func scorch(parent: Node3D, point: Vector3, normal: Vector3) -> void:
	var up: Vector3 = Vector3.UP if absf(normal.y) < 0.99 else Vector3.RIGHT
	var width: float = _settings.mark_size
	var cool: float = _settings.cool_seconds
	var fade: float = _settings.fade_seconds
	var mark: VisualInstance3D
	var tween: Tween
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		var patch: MeshInstance3D = MeshInstance3D.new()
		var plate: QuadMesh = QuadMesh.new()
		plate.size = Vector2.ONE * width
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = FALLBACK
		plate.material = material
		patch.mesh = plate
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(patch)
		patch.global_transform = Transform3D(Basis.looking_at(-normal, up), point + normal * 0.035)
		mark = patch
		tween = patch.create_tween()
		tween.tween_method(func(heat: float) -> void: material.set_shader_parameter("heat", heat), 1.0, 0.0, cool)
	else:
		var decal: Decal = Decal.new()
		decal.texture_albedo = _soot
		decal.texture_emission = _embers
		decal.emission_energy = 8.0
		decal.size = Vector3(width, float(_settings.projection_depth), width)
		decal.normal_fade = 0.55
		parent.add_child(decal)
		var tangent: Vector3 = up.cross(normal).normalized()
		decal.global_transform = Transform3D(Basis(tangent, normal, tangent.cross(normal)), point)
		decal.rotate_object_local(Vector3.UP, randf() * TAU)
		mark = decal
		tween = decal.create_tween()
		tween.tween_property(decal, "emission_energy", 0.0, cool).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	mark.name = "Scorch"
	tween.tween_interval(float(_settings.mark_seconds) - cool - fade)
	if mark is Decal:
		tween.tween_property(mark, "modulate:a", 0.0, fade)
	else:
		tween.tween_property(mark, "transparency", 1.0, fade)
	tween.tween_callback(mark.queue_free)


func sparks(parent: Node3D, point: Vector3, normal: Vector3) -> void:
	var particles: CPUParticles3D = CPUParticles3D.new()
	particles.name = "ImpactSparks"
	particles.emitting = false
	particles.one_shot = true
	particles.explosiveness = 0.95
	particles.amount = int(_settings.spark_count)
	particles.lifetime = _settings.spark_seconds
	particles.spread = 55.0
	particles.initial_velocity_min = _settings.spark_min_speed
	particles.initial_velocity_max = _settings.spark_max_speed
	particles.gravity = Vector3.ZERO
	particles.particle_flag_align_y = true
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fire: StandardMaterial3D = StandardMaterial3D.new()
	fire.albedo_color = Color(1.0, 0.39, 0.06)
	fire.emission_enabled = true
	fire.emission = fire.albedo_color
	fire.emission_energy_multiplier = 9.0
	var streak: BoxMesh = BoxMesh.new()
	streak.size = Vector3(0.075, 0.44, 0.075)
	streak.material = fire
	particles.mesh = streak
	var shrink: Curve = Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(0.45, 0.95))
	shrink.add_point(Vector2(1, 0))
	particles.scale_amount_curve = shrink
	parent.add_child(particles)
	particles.global_transform = Transform3D(Basis.IDENTITY, point + normal * 0.05)
	particles.direction = normal
	particles.finished.connect(particles.queue_free)
	particles.emitting = true
