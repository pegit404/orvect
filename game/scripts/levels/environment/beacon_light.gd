extends MultiMeshInstance3D
## 掛在飛行場景的 StationArmor，不需子節點。只替換 Beacon 表面，保留燈窗及管線。
enum BlinkMode { PULSE, STROBE }

const BEACON: Shader = preload("res://assets/shaders/station_beacon.gdshader")

@export var mode: BlinkMode = BlinkMode.STROBE
@export var speed: float = 2.0
@export var phase_offset: float = 0.0
@export var light_color: Color = Color(1.0, 0.35, 0.05)
@export var min_energy: float = 0.2
@export var max_energy: float = 8.0

var _phase: float = 0.0
var _beacon: ShaderMaterial


func _ready() -> void:
	var source: Mesh = multimesh.mesh
	for index: int in source.get_surface_count():
		var material: Material = source.surface_get_material(index)
		if not material or material.resource_name != "Beacon":
			continue
		var local_mesh: Mesh = source.duplicate() as Mesh
		_beacon = ShaderMaterial.new()
		_beacon.shader = BEACON
		_beacon.set_shader_parameter("signal_color", light_color)
		_beacon.set_shader_parameter("energy_range", Vector2(min_energy, max_energy))
		local_mesh.surface_set_material(index, _beacon)
		multimesh.mesh = local_mesh
		_process(0.0)
		return
	set_process(false)
	push_warning("太空站模型缺少 Beacon 警示燈表面")


func _process(delta: float) -> void:
	_phase = fposmod(_phase + delta * speed, TAU)
	_beacon.set_shader_parameter("phase", _phase + phase_offset)
	_beacon.set_shader_parameter("strobe", mode == BlinkMode.STROBE)
