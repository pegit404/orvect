@tool
extends Node3D
## 掛載於 BasaltRuin/Maze（Node3D），不需預設子節點。砲塔、氣閘與通風口鎖定同場景的 Ship。預覽不寫入場景。
## Blender 套件包含 HullWall、SkyTruss、GateFrame、ReactorPillar 四個網格。

const Sentry := preload("res://scripts/levels/environment/maze_sentry.gd")
const Airlock := preload("res://scripts/levels/environment/maze_airlock.gd")
const Vent := preload("res://scripts/levels/environment/breakable_vent.gd")
const LaserGrid := preload("res://scripts/levels/environment/laser_grid_trap.gd")
const Layout := preload("res://scripts/core/station_layout.gd")
const Beacon := preload("res://scripts/levels/environment/beacon_light.gd")
const KIT: PackedScene = preload("res://assets/models/station/maze_kit.glb")
const UNIT: float = 20.0

@export_tool_button("重新生成迷宮") var rebuild: Callable = _build
@export_tool_button("清除預覽") var clear_preview: Callable = _clear

const CORE: PackedScene = preload("res://scenes/levels/energy_core.tscn")
var _cores: Dictionary[Vector3i, Node3D] = {}
const Alarm := preload("res://scripts/levels/environment/escape_alarm.gd")
var _alarm: Alarm
var _gate_lights: Array[OmniLight3D] = []
var _previous_position: Vector3
var _exit_gate: Airlock
var _ship: Ship
var layout: Layout
var _body: StaticBody3D
var _parts: Dictionary[String, Array] = {}


func _ready() -> void:
	_build()


func _clear() -> void:
	if is_instance_valid(_body):
		_body.free()
	set_physics_process(false)
	_cores.clear()
	_gate_lights.clear()
	_parts.clear()


func _build() -> void:
	_clear()
	layout = Layout.new()
	_body = StaticBody3D.new()
	_body.name = "GeneratedMaze"
	add_child(_body)
	_body.add_to_group(&"maze_walls")
	for cell: Vector3i in layout.paths:
		for direction: Vector3i in Layout.DIRECTIONS:
			var other: Vector3i = cell + direction
			var outer: bool = not layout.inside(other)
			# 相鄰格只共用一面牆。
			if not outer and direction.x + direction.y + direction.z < 0:
				continue
			var face: Transform3D = _face(cell, direction)
			if cell == layout.vent_exit and other == layout.vent_entry:
				_vent(face)
			elif layout.paths[cell].has(other):
				var index: int = layout.route.find(cell)
				var neighbor: int = layout.route.find(other)
				if outer or (index >= 0 and neighbor >= 0 and absi(index - neighbor) == 1):
					_gate(face)
			else:
				var skylight: bool = outer and direction.y != 0 and (cell.x + cell.z) % 2 == 0
				_part("SkyTruss" if skylight else "HullWall", face)
				_box(face, Vector3(20, 20, 1.6 if skylight else 2.06))
		if layout.paths[cell].size() == 1:
			var back: Vector3i = cell - layout.paths[cell][0]
			var mount: Transform3D = _face(cell, back).translated_local(Vector3(0, 0, -2))
			_part("ReactorPillar", mount)
			_box(mount, Vector3(3.8, 15, 1.78))
	var kit: Node = KIT.instantiate()
	for key: String in _parts:
		var piece: MeshInstance3D = kit.find_child(key, true, false) as MeshInstance3D
		_batch(key, piece.mesh)
	kit.free()
	_install_grids()
	var index: int = int(Layout.CONFIG.data.airlock.route_index)
	var cell: Vector3i = layout.route[index + 1]
	var door: Airlock = Airlock.new()
	door.name = "Airlock"
	door.transform = _face(cell, layout.route[index] - cell)
	door.aperture = layout.cell_size * 0.8
	if not Engine.is_editor_hint():
		door.ship = get_node_or_null("../../Ship") as Ship
	_body.add_child(door)
	_ship = door.ship
	_exit_gate = Airlock.new()
	_exit_gate.name = "ExitGate"
	_exit_gate.position = layout.center(layout.route[-1]) + Vector3.FORWARD * layout.cell_size * 0.5
	_exit_gate.aperture = door.aperture
	_exit_gate.exit_layout = layout
	_body.add_child(_exit_gate)
	for target: Vector3i in layout.core_cells:
		var core: Node3D = CORE.instantiate() as Node3D
		core.position = layout.center(target)
		_body.add_child(core)
		_cores[target] = core
	set_physics_process(is_instance_valid(_ship))
	var turret: Sentry = Sentry.new()
	turret.name = "Sentry"
	var junction: Vector3i = layout.route[int(Layout.CONFIG.data.sentry.route_index)]
	turret.position = layout.center(junction) + Vector3.UP * (layout.cell_size * 0.5 - 4.5)
	turret.ship = door.ship
	_body.add_child(turret)
	if not Engine.is_editor_hint():
		var drone: StaticBody3D = preload("res://scripts/levels/environment/patrol_drone.gd").new()
		drone.name = "PatrolDrone"
		var patrol: int = int(Layout.CONFIG.data.drone.route_index)
		var lift: Vector3 = Vector3.UP * float(Layout.CONFIG.data.drone.height)
		drone.start = layout.center(layout.route[patrol]) + lift
		drone.end = layout.center(layout.route[patrol + 1]) + lift
		drone.ship = _ship
		_body.add_child(drone)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_ship):
		return
	if layout.escape == Layout.Escape.RUNNING:
		var current: Vector3 = _exit_gate.to_local(_ship.global_position)
		var width: float = _exit_gate.aperture if _ship.is_operable() and _exit_gate.state == Airlock.State.OPEN else 0.0
		layout.advance_escape(delta, _previous_position, current, width)
		_previous_position = current
		if layout.escape == Layout.Escape.RUNNING:
			_alarm.update_alarm(_ship, layout, delta)
		else:
			_alarm.finish()
			set_physics_process(false)
		return
	if not _ship.is_operable():
		return
	var local_position: Vector3 = to_local(_ship.global_position)
	for cell: Vector3i in layout.core_cells:
		if not _cores.has(cell):
			continue
		var core: Node3D = _cores[cell]
		core.rotate_y(delta)
		if layout.collect_core(cell, local_position):
			core.queue_free()
			_cores.erase(cell)
			_exit_gate.refresh_exit()
			if layout.exit_unlocked():
				_previous_position = _exit_gate.to_local(_ship.global_position)
				_alarm = Alarm.new()
				_alarm.name = "EscapeAlarm"
				_body.add_child(_alarm)
				_alarm.start(_ship, _gate_lights)


func _vent(face: Transform3D) -> void:
	# 固定框從四邊向內延伸，淨寬為半格。
	var center: float = layout.cell_size * 0.375
	for edge: float in [-center, center]:
		_frame_bar(face.translated_local(Vector3(edge, 0, 0)), Vector3(5, 20, 2))
		_frame_bar(face.translated_local(Vector3(0, edge, 0)), Vector3(10, 5, 2))
	var vent: Vent = Vent.new()
	vent.name = "Vent"
	vent.transform = face
	vent.width = layout.cell_size * 0.5
	if not Engine.is_editor_hint():
		vent.ship = get_node_or_null("../../Ship") as Ship
		vent.breached.connect(layout.open_vent)
	_body.add_child(vent)


func _frame_bar(face: Transform3D, dimensions: Vector3) -> void:
	_box(face, dimensions)
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = dimensions * layout.cell_size / UNIT
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.14, 0.18, 0.24)
	mat.metallic = 0.8
	mesh.material = mat
	var bar: MeshInstance3D = MeshInstance3D.new()
	bar.mesh = mesh
	bar.transform = face
	_body.add_child(bar)


func _install_grids() -> void:
	var offsets: Array = Layout.CONFIG.data.laser.offsets
	var count: int = 0
	for i: int in layout.route.size():
		var cell: Vector3i = layout.route[i]
		var incoming: Vector3i = cell - layout.route[i - 1] if i > 0 else Vector3i.FORWARD
		var outgoing: Vector3i = layout.route[i + 1] - cell if i + 1 < layout.route.size() else Vector3i.FORWARD
		if incoming != outgoing:
			continue
		# 放在直道的內側門框，入口外與轉角留出等待空間。
		var face: Vector3i = -incoming if i == layout.route.size() - 1 else outgoing
		var grid: LaserGrid = LaserGrid.new()
		grid.name = "LaserGrid%d" % (count + 1)
		grid.transform = _face(cell, face)
		grid.aperture = layout.cell_size * 0.8
		grid.start_offset = float(offsets[count])
		_body.add_child(grid)
		count += 1
		if count == offsets.size():
			break


func _face(cell: Vector3i, direction: Vector3i) -> Transform3D:
	var axis: Vector3 = Vector3(direction)
	var up: Vector3 = Vector3.FORWARD if direction.y != 0 else Vector3.UP
	var basis_axes: Basis = Basis.looking_at(-axis, up)
	return Transform3D(basis_axes, layout.center(cell) + axis * layout.cell_size * 0.5)


func _gate(face: Transform3D) -> void:
	_part("GateFrame", face)
	# 模擬門框在艦身的反光，距離限制在半格以內。
	var light: OmniLight3D = OmniLight3D.new()
	light.position = face.origin + face.basis.y * layout.cell_size * 0.32
	light.light_color = Color(0.37, 0.78, 1.0)
	light.light_energy = 4.0
	light.omni_range = layout.cell_size * 0.49
	light.omni_attenuation = 0.85
	_body.add_child(light)
	_gate_lights.append(light)
	for side: float in [-8.55, 8.55]:
		_box(face.translated_local(Vector3(side, 0, 0)), Vector3(1, 18, 2))
		_box(face.translated_local(Vector3(0, side, 0)), Vector3(16.1, 1, 2))


func _part(key: String, face: Transform3D) -> void:
	if not _parts.has(key):
		_parts[key] = []
	_parts[key].append(face.scaled_local(Vector3.ONE * layout.cell_size / UNIT))


func _box(face: Transform3D, dimensions: Vector3) -> void:
	var collider: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = dimensions * layout.cell_size / UNIT
	collider.shape = shape
	collider.transform = face
	_body.add_child(collider)


func _batch(key: String, mesh: Mesh) -> void:
	var batch: MultiMesh = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = _parts[key].size()
	for i: int in batch.instance_count:
		batch.set_instance_transform(i, _parts[key][i])
	var visual: MultiMeshInstance3D
	if key == "ReactorPillar" and not Engine.is_editor_hint():
		var beacon: Beacon = Beacon.new()
		beacon.mode = Beacon.BlinkMode.PULSE
		beacon.min_energy = 1.3
		beacon.max_energy = 5.0
		visual = beacon
	else:
		visual = MultiMeshInstance3D.new()
	visual.name = key
	visual.multimesh = batch
	_body.add_child(visual)
