@tool
extends StaticBody3D
## 掛載於 GeneratedMaze/Vent（StaticBody3D），自行建立柵欄、碰撞與脈衝。
## 由 StationMaze 指定飛行場景的 Ship（CharacterBody3D），只有標記面能鎖定。

signal breached

const DATA: JSON = preload("res://data/station_maze.json")
var settings: Dictionary = DATA.data.vent
var ship: Ship
var width: float
var remaining: int = int(settings.hits)
var _panels: Array[Node3D] = []
var _barrier: CollisionShape3D
var _rim: StandardMaterial3D


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group(&"pulse_targets")
	add_to_group(&"maze_walls")
	add_to_group(&"breakable_grid")
	var steel: StandardMaterial3D = StandardMaterial3D.new()
	steel.albedo_color = Color(0.25, 0.31, 0.37)
	steel.metallic = 0.8
	steel.roughness = 0.46
	_rim = _glow(Color(1.0, 0.38, 0.02))
	var amber: StandardMaterial3D = _glow(Color(1.0, 0.22, 0.01))
	for side: float in [-1.0, 1.0]:
		_block(self, Vector3(side * width * 0.5, 0, 0), Vector3(0.55, width, 1.2), steel)
		_block(self, Vector3(0, side * width * 0.5, 0), Vector3(width, 0.55, 1.2), steel)
		for face: float in [-0.64, 0.64]:
			_block(self, Vector3(side * width * 0.5, 0, face), Vector3(0.14, width, 0.08), _rim)
			_block(self, Vector3(0, side * width * 0.5, face), Vector3(width, 0.14, 0.08), _rim)
	var pitch: float = width / remaining
	for i: int in remaining:
		var panel: Node3D = Node3D.new()
		add_child(panel)
		_panels.append(panel)
		panel.position.y = pitch * (i + 0.5) - width * 0.5
		for j: int in 5:
			var y: float = pitch * ((j + 0.5) / 5.0 - 0.5)
			_block(panel, Vector3(0, y, 0), Vector3(width, pitch * 0.135, 0.45), steel)
		for sign_x: float in [-1.0, 1.0]:
			_block(panel, Vector3(sign_x * width * 0.31, 0, 0.28), Vector3(0.45, pitch, 0.22), steel)
			var stripe: MeshInstance3D = _block(panel, Vector3(sign_x * 1.05, 0, 0.33), Vector3(2.45, 0.34, 0.15), amber)
			stripe.rotation.z = sign_x * 0.48
	_barrier = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(width, width, 0.9)
	_barrier.shape = box
	add_child(_barrier)


func _block(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	parent.add_child(part)
	return part


func _glow(color: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color.BLACK
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 4.0
	return mat


func pulse_target() -> Vector3:
	if remaining > 0 and is_instance_valid(ship) and _can_lock():
		return _panels.back().global_position
	return Vector3.INF


func receive_pulse(damage: int = 1) -> void:
	for index: int in mini(remaining, damage):
		remaining -= 1
		var panel: Node3D = _panels.pop_back()
		panel.queue_free()
	# 逐段移除實體，讓已打開的部分不會留下隱形牆。
	if remaining == 0:
		_barrier.disabled = true
		_rim.emission = Color(0.04, 1.0, 0.32)
		breached.emit()
	else:
		var height: float = width * remaining / float(settings.hits)
		(_barrier.shape as BoxShape3D).size.y = height
		_barrier.position.y = (height - width) * 0.5


func _can_lock() -> bool:
	var source: Vector3 = ship.global_position
	var offset: Vector3 = global_position - source
	if offset.length() > float(settings.range_m) or offset.dot(global_basis.z) >= 0.0:
		return false
	if -ship.global_basis.z.dot(offset.normalized()) < cos(deg_to_rad(float(settings.angle_deg))):
		return false
	var target: Vector3 = _panels.back().global_position
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(source, target, 5)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.get("collider") == self
