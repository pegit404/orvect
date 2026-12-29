extends MultiMeshInstance3D
## 掛在 BasaltRuin/Maze 下，無預設子節點。由雷達在路線或門狀態改變時更新。
const Layout := preload("res://scripts/core/station_layout.gd")
const FLOW: Shader = preload("res://assets/shaders/maze_flow.gdshader")
var _material: ShaderMaterial = ShaderMaterial.new()
var _phase: float = 0.0
var _settings: Dictionary = Layout.CONFIG.data.light_trail


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material.shader = FLOW
	material_override = _material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = QuadMesh.new()
	hide()


func _process(delta: float) -> void:
	if visible:
		_phase = fposmod(_phase + delta * float(_settings.pulses_per_second), 1.0)
		_material.set_shader_parameter("phase", _phase)


func refresh(layout: Layout, path: Array[Vector3i], exit_open: bool, blocked_step: Vector3i, returning: bool = false) -> void:
	var strips: Array[Transform3D] = []
	var escape: bool = layout.exit_unlocked()
	_material.set_shader_parameter("tint", Color("38ff99") if escape or returning else Color("bb61ff"))
	for i: int in range(mini(path.size(), int(_settings.cells_ahead))):
		var cell: Vector3i = path[i]
		if i > 0:
			_half(strips, layout, cell, cell - path[i - 1], -1.0)
		if i + 1 < path.size():
			_half(strips, layout, cell, path[i + 1] - cell, 1.0)
		elif blocked_step != Vector3i.ZERO:
			# 僅照亮氣閘前半段，門後維持熄滅。
			_half(strips, layout, cell, blocked_step, 1.0)
		elif escape and exit_open and cell == layout.route[-1]:
			_half(strips, layout, cell, Vector3i.FORWARD, 1.0)
	multimesh.instance_count = strips.size()
	for i: int in strips.size():
		multimesh.set_instance_transform(i, strips[i])
	visible = not strips.is_empty()


# 分開處理進入與離開格子的半段，轉角可換牆面，井道沿上下方向流動。
func _half(strips: Array[Transform3D], layout: Layout, cell: Vector3i, step: Vector3i, side: float) -> void:
	var axis: Vector3 = Vector3(step)
	var size: float = layout.cell_size
	for normal: Vector3i in Layout.DIRECTIONS:
		if Vector3(normal).dot(axis) != 0.0 or layout.paths[cell].has(cell + normal):
			continue
		var wall: Vector3 = Vector3(normal)
		var center: Vector3 = layout.center(cell) + size * (wall * 0.435 + axis * side * 0.23)
		var basis_axes: Basis = Basis(axis * size * 0.42, wall.cross(axis) * size * 0.055, wall)
		strips.append(Transform3D(basis_axes, center))
