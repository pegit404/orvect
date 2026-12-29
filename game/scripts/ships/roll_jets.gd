extends Node3D
## 掛在 Ship/Visual/RollJets（Node3D），無預設子節點。左右翼尖各有上下兩個短噴嘴。

var _jets: Array[CPUParticles3D] = []
var _torque: Array[float] = []


func _ready() -> void:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.8, 2.3, 2.6, 1.0)
	var streak: BoxMesh = BoxMesh.new()
	streak.size = Vector3(0.026, 0.13, 0.026)
	streak.material = mat
	var fade: Gradient = Gradient.new()
	fade.colors = PackedColorArray([Color.WHITE, Color(0.55, 0.81, 1.0, 0)])
	for wing: float in [-1.0, 1.0]:
		for side: float in [-1.0, 1.0]:
			var jet: CPUParticles3D = CPUParticles3D.new()
			jet.emitting = false
			jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			jet.position = Vector3(wing * 1.37, 0.03 if side > 0 else -0.23, 0.72)
			jet.mesh = streak
			jet.local_coords = true
			jet.direction = Vector3.UP * side
			jet.gravity = Vector3.ZERO
			jet.spread = 10.0
			jet.particle_flag_align_y = true
			jet.amount = 22
			jet.lifetime = 0.12
			jet.initial_velocity_min = 3.2
			jet.initial_velocity_max = 6.0
			jet.color_ramp = fade
			add_child(jet)
			_jets.append(jet)
			_torque.append(wing * side)


func apply_thrust(torque: float) -> void:
	for i: int in _jets.size():
		_jets[i].emitting = torque * _torque[i] > 0.1
