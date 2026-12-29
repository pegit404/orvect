extends Node3D
# 掛載於 Ship/Visual/ShipModel（Node3D），無需預設子節點。
const MODEL: PackedScene = preload("res://assets/models/ember/folding/ember_folding.glb")
const THRUSTER_SHADER: Shader = preload("res://assets/shaders/ember_thruster.gdshader")
const VFX_DATA: String = "res://data/ember_thruster_vfx.json"
## 僅在飛行場景為兩側噴口加裝發光環。主選單沿用原本的尾焰。
@export var nozzle_rim: bool = false
var _rim_material: StandardMaterial3D
var current: Node3D
var thrust_level: float = 0.0
var _flow_phase: float = 0.0
var _thrusters: Array[MeshInstance3D] = []
var _materials: Array[ShaderMaterial] = []
var _vfx: Dictionary = {}

func _ready() -> void:
	current = MODEL.instantiate() as Node3D
	add_child(current)
	# 飛行固定在收納姿態，兩側砲塔與引擎尾焰保留。
	var deck: AnimationPlayer = current.get_node("AnimationPlayer") as AnimationPlayer
	deck.play(&"DeckFold")
	deck.advance(0.0)
	deck.pause()
	FleetStyle.apply(current)
	_vfx = JSON.parse_string(FileAccess.get_file_as_string(VFX_DATA)) as Dictionary
	var bounds: AABB
	var inverse: Transform3D = global_transform.affine_inverse()
	var first: bool = true
	for node: Node in current.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh.name.begins_with("Exhaust_"):
			_setup_thruster(mesh)
			continue  # 尾焰不參與船身尺寸與置中。
		var box: AABB = (inverse * mesh.global_transform) * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	var factor: float = minf(3.9 / bounds.size.x, 4.2 / bounds.size.z)
	current.position = (current.position - bounds.get_center()) * factor
	current.scale *= factor
	print("Flight model: ", current.name, " ", bounds.size * factor)


## 掛載於 Ship/Visual/ShipModel；只替換 GLB 的 Exhaust_*，不變動船體。
func _setup_thruster(mesh: MeshInstance3D) -> void:
	var box: AABB = mesh.get_aabb()
	var center: Vector3 = box.get_center()
	center.z = box.position.z
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = THRUSTER_SHADER
	material.set_shader_parameter("nozzle_center", center)
	material.set_shader_parameter("plume_length", maxf(box.size.z, 0.001))
	material.set_shader_parameter("side_phase", float(_thrusters.size()) * 1.7)
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Shader 延伸後仍不會被原本包圍盒過早剔除。
	var expanded: AABB = box.grow(maxf(box.size.x, box.size.y) * 0.15)
	expanded.size.z += box.size.z * maxf(0.0, float(_vfx["max_length"]) - 1.0)
	mesh.custom_aabb = expanded
	if nozzle_rim:
		_add_nozzle_rim(mesh, center)
	_thrusters.append(mesh)
	_materials.append(material)
	_update_thrusters(true)


func _add_nozzle_rim(plume: MeshInstance3D, center: Vector3) -> void:
	if not _rim_material:
		_rim_material = StandardMaterial3D.new()
		_rim_material.albedo_color = Color.BLACK
		_rim_material.emission_enabled = true
		_rim_material.emission = Color(0.23, 0.72, 1.0)
	var ring: TorusMesh = TorusMesh.new()
	var radius: float = _vfx.rim_radius
	var half_width: float = _vfx.rim_half_width
	ring.inner_radius = radius - half_width
	ring.outer_radius = radius + half_width
	ring.rings = 40
	ring.ring_segments = 8
	var rim: MeshInstance3D = MeshInstance3D.new()
	rim.name = "NozzleRim"
	rim.mesh = ring
	rim.set_surface_override_material(0, _rim_material)
	rim.rotation.x = PI / 2.0
	rim.position = center + Vector3.BACK * float(_vfx.rim_offset)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plume.add_child(rim)


## 由實際飛行狀態傳入已正規化的主引擎推力，不用速度冒充推力。
func update_thrust(target: float, enabled: bool, delta: float) -> void:
	var desired: float = clampf(target, 0.0, 1.0) if enabled else 0.0
	var rate: float = float(_vfx["response_up"] if desired > thrust_level else _vfx["response_down"])
	thrust_level = lerpf(thrust_level, desired, 1.0 - exp(-rate * delta))
	_flow_phase = fposmod(_flow_phase + delta * lerpf(float(_vfx["flow_idle"]), float(_vfx["flow_max"]), _visual_power()), 4096.0)
	_update_thrusters(enabled)


func reset_thrust() -> void:
	thrust_level = 0.0
	_flow_phase = 0.0
	_update_thrusters(true)


## 暫定：高推力時才明顯拉長、提亮並加速尾焰，不影響船速。
func _visual_power() -> float:
	return pow(thrust_level, float(_vfx["power_curve"]))


func _update_thrusters(enabled: bool) -> void:
	if _rim_material:
		_rim_material.emission_energy_multiplier = lerpf(_vfx.rim_idle_energy, _vfx.rim_thrust_energy, _visual_power())
	for index: int in _thrusters.size():
		_thrusters[index].visible = enabled
		var material: ShaderMaterial = _materials[index]
		material.set_shader_parameter("thrust", thrust_level)
		material.set_shader_parameter("extension", lerpf(float(_vfx["idle_length"]), float(_vfx["max_length"]), _visual_power()))
		material.set_shader_parameter("intensity", lerpf(float(_vfx["idle_brightness"]), float(_vfx["max_brightness"]), _visual_power()))
		material.set_shader_parameter("flow_phase", _flow_phase)
