@tool
extends StaticBody3D
## 掛載於 GeneratedMaze/Airlock 或 ExitGate（StaticBody3D），自行建立門扇、碰撞和兩面接點。
## StationMaze 指定同場景的 Ship，射擊沿用通風口的雙脈衝。

const CONFIG: JSON = preload("res://data/station_maze.json")
enum State { LOCKED, OPENING, OPEN }

const Layout := preload("res://scripts/core/station_layout.gd")
var exit_layout: Layout
var ship: Ship
var aperture: float
var state: State = State.LOCKED
var settings: Dictionary = CONFIG.data.airlock
var _timer: float = 0.0
var _leaves: Array[Node3D] = []
var _shapes: Array[CollisionShape3D] = []
var _signal: StandardMaterial3D
var _labels: Array[Label3D] = []


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group(&"pulse_targets")
	add_to_group(&"maze_walls")
	add_to_group(&"airlock")
	set_physics_process(not Engine.is_editor_hint())
	var armor: StandardMaterial3D = StandardMaterial3D.new()
	armor.albedo_color = Color(0.23, 0.29, 0.34)
	armor.metallic = 0.76
	armor.roughness = 0.42
	var trim: StandardMaterial3D = StandardMaterial3D.new()
	trim.albedo_color = Color(0.045, 0.062, 0.08)
	_signal = StandardMaterial3D.new()
	_signal.emission_enabled = true
	_signal.emission = Color(1.0, 0.22, 0.015)
	_signal.emission_energy_multiplier = 3.8
	var half: float = aperture * 0.5
	for side: float in [-1.0, 1.0]:
		var shape: CollisionShape3D = CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		_shapes.append(shape)
		add_child(shape)
		# 每側四片依序收入門框，最外側碰撞不伸進相鄰通道。
		var pitch: float = half / 4.0
		for i: int in 4:
			var leaf: Node3D = Node3D.new()
			leaf.name = "DoorPanel%d" % _leaves.size()
			_leaves.append(leaf)
			add_child(leaf)
			_panel(leaf, Vector3.ZERO, Vector3(pitch, aperture, 1.0), trim)
			for face: float in [-1.0, 1.0]:
				for row: int in range(-2, 3):
					_panel(leaf, Vector3(0, row * aperture / 5.0, face * 0.57), Vector3(pitch - 0.14, aperture / 5.0 - 0.16, 0.16), armor)
				var chevron: MeshInstance3D = _panel(leaf, Vector3(0, 0, face * 0.71), Vector3(0.18, 2.2, 0.08), _signal)
				chevron.rotation.z = side * 0.53
				if i == 0:
					_panel(leaf, Vector3(-side * (pitch * 0.5 - 0.16), 0, face * 0.72), Vector3(0.1, aperture - 1, 0.08), _signal)
		# 雙面接點皆固定在門框上，不跟著門扇移動。
		var point: Vector3 = _switch(side)
		_panel(self, point - Vector3.BACK * side * 0.33, Vector3(2.6, 3.2, 0.6), trim)
		_panel(self, point, Vector3(1.54, 1.54, 0.14), _signal).rotation.z = PI / 4
		_panel(self, point + Vector3.BACK * side * 0.11, Vector3(1.02, 1.02, 0.12), trim).rotation.z = PI / 4
		_panel(self, point + Vector3.BACK * side * 0.21, Vector3(0.54, 0.54, 0.12), _signal)
		var label: Label3D = Label3D.new()
		label.position = point + Vector3.UP * 2.15
		label.rotation.y = PI if side < 0.0 else 0.0
		label.text = "左鍵射擊接點"
		label.pixel_size = 0.021
		label.outline_size = 12
		_labels.append(label)
		add_child(label)
	_slide(0.0)
	if exit_layout != null:
		_signal.emission = Color(0.47, 0.08, 1.0)
		set_physics_process(false)
		refresh_exit()


func refresh_exit() -> void:
	if state != State.LOCKED:
		return
	for label: Label3D in _labels:
		label.text = "撤離門 %d/%d" % [exit_layout.collected.size(), exit_layout.core_cells.size()]
	if exit_layout.exit_unlocked():
		_open()
		set_physics_process(true)


func _switch(side: float) -> Vector3:
	return Vector3(aperture * 0.5 + 0.8, 0, side * 2.1)


func _panel(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.material = mat
	mesh.size = size
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	parent.add_child(part)
	return part


func _physics_process(delta: float) -> void:
	if state == State.OPENING:
		_timer += delta
		var duration: float = settings.open_seconds
		_slide(smoothstep(0.0, duration, _timer))
		if _timer >= duration:
			state = State.OPEN
			_signal.emission = Color(0.05, 1.0, 0.28)
			for label: Label3D in _labels:
				label.text = "已開啟"
			set_physics_process(false)
		return


func pulse_target() -> Vector3:
	if exit_layout != null or state != State.LOCKED or not is_instance_valid(ship):
		return Vector3.INF
	var side: float = signf(to_local(ship.global_position).z)
	var target: Vector3 = to_global(_switch(side))
	return target if _locked(target) else Vector3.INF


func receive_pulse(_damage: int = 1) -> void:
	_open()


func _open() -> void:
	state = State.OPENING
	_timer = 0.0
	_signal.emission = Color(0.07, 0.65, 1.0)
	for label: Label3D in _labels:
		label.text = "開啟中"


func _locked(target: Vector3) -> bool:
	var offset: Vector3 = target - ship.global_position
	if offset.length() > float(settings.range_m) or absf(to_local(ship.global_position).z) < 2.5:
		return false
	if -ship.global_basis.z.dot(offset.normalized()) < cos(deg_to_rad(float(settings.angle_deg))):
		return false
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ship.global_position, target, 5)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _slide(progress: float) -> void:
	var half: float = aperture * 0.5
	var width: float = half * (1.0 - progress)
	for i: int in _leaves.size():
		var side: float = -1.0 if i < 4 else 1.0
		var leaf: Node3D = _leaves[i]
		var x: float = half * ((i % 4 + 0.5) / 4.0 + progress)
		leaf.position.x = side * minf(x, half + half / 8.0)
		leaf.visible = x < half + half / 8.0
	for i: int in _shapes.size():
		var shape: CollisionShape3D = _shapes[i]
		shape.disabled = width < 0.01
		if not shape.disabled:
			(shape.shape as BoxShape3D).size = Vector3(width, aperture, 1.52)
			shape.position.x = (-1.0 if i == 0 else 1.0) * (half - width * 0.5)
