@tool
extends Node3D
## 掛載於迷宮門框中心的 Node3D，無預設子節點。自建 LaserBeams、DamageZone。
## 只偵測第 2 層的 Ship，經由原有 Hull 扣除耐久。

const Cycle := preload("res://scripts/core/laser_cycle.gd")

@export var aperture: float = 24.0
@export var start_offset: float = 0.0
@export var beam_count: int = 5
@export var beam_radius: float = 0.5
@export_tool_button("重建電網") var rebuild: Callable = _build

var cycle: Cycle
var _zone: Area3D
var _beams: Node3D
var _material: StandardMaterial3D
var _cooldowns: Dictionary[int, float] = {}


func _ready() -> void:
	_build()
	set_physics_process(not Engine.is_editor_hint())


func _build() -> void:
	if is_instance_valid(_zone):
		_zone.free()
		_beams.free()
	cycle = Cycle.new(start_offset)
	_cooldowns.clear()
	_beams = Node3D.new()
	_beams.name = "LaserBeams"
	add_child(_beams)
	_material = StandardMaterial3D.new()
	_material.albedo_color = Color.BLACK
	_material.emission_enabled = true
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = beam_radius
	mesh.bottom_radius = beam_radius
	mesh.height = aperture
	mesh.material = _material
	for i: int in beam_count:
		var beam: MeshInstance3D = MeshInstance3D.new()
		beam.mesh = mesh
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.rotation.z = PI * 0.5
		beam.position.y = aperture * (float(i + 1) / (beam_count + 1) - 0.5)
		_beams.add_child(beam)
	_zone = Area3D.new()
	_zone.name = "DamageZone"
	_zone.collision_layer = 0
	_zone.collision_mask = 2
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(aperture, aperture, float(Cycle.CONFIG.data.laser.zone_depth))
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = box
	_zone.add_child(shape)
	add_child(_zone)
	_display()


func _physics_process(delta: float) -> void:
	cycle.advance(delta)
	_display()
	for id: int in _cooldowns.keys():
		_cooldowns[id] -= delta
		if _cooldowns[id] <= 0.000001:
			_cooldowns.erase(id)
	if cycle.phase != Cycle.Phase.ACTIVE:
		return
	# 整個門洞通電，預警時已進入的船也要在啟動時受傷。
	for body: Node3D in _zone.get_overlapping_bodies():
		var ship: Ship = body as Ship
		if not ship or not ship.is_operable():
			continue
		var id: int = ship.get_instance_id()
		if not _cooldowns.has(id):
			_cooldowns[id] = cycle.hit_cooldown
			ship.hull.take_damage(cycle.damage)


func _display() -> void:
	_beams.visible = cycle.phase != Cycle.Phase.SAFE
	if not _beams.visible:
		return
	var warning: bool = cycle.phase == Cycle.Phase.WARNING
	var color: Color = Color(1.0, 0.4, 0.055) if warning else Color(1.0, 0.045, 0.015)
	_material.emission = color
	var pulse: float = 0.55 + 0.45 * cos(cycle.elapsed * TAU * 3.0)
	_material.emission_energy_multiplier = 1.5 * pulse if warning else 7.0
	var width: float = 0.25 if warning else 1.0
	for child: Node in _beams.get_children():
		(child as MeshInstance3D).scale = Vector3(width, 1.0, width)
