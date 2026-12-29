extends Node3D
## 掛在 GeneratedMaze 下，無預設子節點。使用同層 GateFrame、門燈及 Ship/HitFeedback。
const Burst := preload("res://scripts/levels/environment/burst_particles.gd")
const Layout := preload("res://scripts/core/station_layout.gd")
const Feedback := preload("res://scripts/ships/hit_feedback.gd")
const CONFIG: JSON = preload("res://data/station_maze.json")
const VOICE: JSON = preload("res://data/ai_voice.json")
var _siren: AudioStreamPlayer = AudioStreamPlayer.new()
var _rupture: AudioStreamPlayer = AudioStreamPlayer.new()
var _siren_wait: float = 0.0
var _settings: Dictionary = CONFIG.data.evacuation.effects
var _lights: Array[OmniLight3D] = []
var _trim: Array[StandardMaterial3D] = []
var _frame: MultiMeshInstance3D
var _original: Mesh
var _feedback: Feedback
var _flash: OmniLight3D
var _burst: Node3D
var _age: float = INF
var _wait: float = 0.0
var _phase: float = 0.0
var _side: float = 1.0


func start(ship: Ship, lights: Array[OmniLight3D]) -> void:
	_feedback = ship.get_node("HitFeedback") as Feedback
	_lights = lights
	_siren.stream = preload("res://assets/audio/evacuation_alarm.wav")
	_siren.volume_db = -20.0
	add_child(_siren)
	_rupture.stream = preload("res://assets/audio/hull_rupture.wav")
	_rupture.volume_db = -13.0
	add_child(_rupture)
	_frame = get_node("../GateFrame") as MultiMeshInstance3D
	_original = _frame.multimesh.mesh
	var mesh: Mesh = _original.duplicate() as Mesh
	for i: int in mesh.get_surface_count():
		var surface: StandardMaterial3D = mesh.surface_get_material(i) as StandardMaterial3D
		if surface and surface.emission_enabled:
			var strip: StandardMaterial3D = surface.duplicate() as StandardMaterial3D
			strip.emission = Color(1.0, 0.025, 0.006)
			strip.albedo_color = strip.emission
			mesh.surface_set_material(i, strip)
			_trim.append(strip)
	_frame.multimesh.mesh = mesh
	_burst = Node3D.new()
	add_child(_burst)
	_flash = OmniLight3D.new()
	_flash.light_color = Color(1, 0.28, 0.045)
	_flash.light_energy = 0.0
	_flash.omni_range = _settings.flash_range_m
	_burst.add_child(_flash)
	var fire: SphereMesh = SphereMesh.new()
	fire.radial_segments = 8
	fire.rings = 4
	Burst.add(_burst, fire, int(_settings.fire_count), 0.52, 6.0, Color(1, 0.19, 0.015))
	var spark: BoxMesh = BoxMesh.new()
	spark.size = Vector3(0.035, 0.035, 0.46)
	Burst.add(_burst, spark, int(_settings.spark_count), 0.88, 16.0, Color(1, 0.54, 0.08))
	var shard: BoxMesh = BoxMesh.new()
	shard.size = Vector3(0.32, 0.065, 0.54)
	Burst.add(_burst, shard, int(_settings.shard_count), 1.45, 8.0, Color(0.52, 0.56, 0.61))


func update_alarm(ship: Ship, layout: Layout, delta: float) -> void:
	var urgent: bool = layout.seconds_left <= float(CONFIG.data.evacuation.urgent_seconds)
	_siren_wait -= delta
	if _siren_wait <= 0.0:
		_siren.play()
		_siren_wait = float(VOICE.data.urgent_alarm_seconds if urgent else VOICE.data.alarm_seconds)
	_phase += delta * TAU * float(_settings.urgent_hz if urgent else _settings.hz)
	var pulse: float = (cos(_phase) + 1.0) * 0.5
	for lamp: OmniLight3D in _lights:
		lamp.light_color = Color(1, 0.025, 0.006)
		lamp.light_energy = lerpf(2.0, 12.0, pulse)
	for strip: StandardMaterial3D in _trim:
		strip.emission_energy_multiplier = lerpf(0.7, 4.0, pulse)
	_wait -= delta
	_age += delta
	if _wait <= 0.0 and ship.is_operable() and layout.inside(Vector3i((get_parent_node_3d().to_local(ship.global_position) / layout.cell_size + Vector3(layout.size) * 0.5).floor())):
		_side *= -1.0
		var direction: Vector3 = (-ship.global_basis.z + ship.global_basis.x * _side * 0.72 + ship.global_basis.y * 0.35).normalized()
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ship.global_position, ship.global_position + direction * layout.cell_size, 1, [ship.get_rid()])
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
		_wait = float(_settings.urgent_interval if urgent else _settings.interval)
		if not hit.is_empty():
			_burst.global_position = hit.position + hit.normal * 0.5
			for child: Node in _burst.get_children():
				if child is CPUParticles3D:
					child.restart()
					child.emitting = true
			_rupture.play()
			_age = 0.0
	if is_inf(_age):
		return
	var fade: float = maxf(0.0, 1.0 - _age / float(_settings.shake_seconds))
	_flash.light_energy = float(_settings.flash_energy) * fade * fade
	_feedback.environment_offset(Vector2(sin(_age * 81), cos(_age * 107)) * fade * float(_settings.shake_m))


func finish() -> void:
	_frame.multimesh.mesh = _original
	for lamp: OmniLight3D in _lights:
		lamp.light_color = Color(0.37, 0.78, 1.0)
		lamp.light_energy = 4.0
	_feedback.environment_offset(Vector2.ZERO)
	queue_free()
