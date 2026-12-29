extends Node3D
## 動態掛在 Ship/Visual 下，建立砲座、砲管和 Muzzle（OmniLight3D），不需預設子節點。
var muzzle: OmniLight3D = OmniLight3D.new()
var _head: Node3D = Node3D.new()
var _energy: StandardMaterial3D = StandardMaterial3D.new()
var _orb: MeshInstance3D = MeshInstance3D.new()
var _flash: float = 0.0
const TINT: Color = Color(1.0, 0.38, 0.055)


func _ready() -> void:
	name = "CentralCannon"
	position = Vector3(0, 0.36, -0.24)
	var armor: StandardMaterial3D = StandardMaterial3D.new()
	armor.albedo_color = Color(0.32, 0.37, 0.43)
	armor.metallic = 0.85
	armor.roughness = 0.36
	_energy.emission_enabled = true
	_energy.albedo_color = TINT
	_energy.emission = TINT
	_cylinder(self, 0.27, 0.22, Vector3(0, -0.08, 0), armor)
	add_child(_head)
	_cylinder(_head, 0.16, 0.55, Vector3(0, 0, -0.14), armor)
	_cylinder(_head, 0.078, 1.0, Vector3(0, 0, -0.88), _energy)
	for side: float in [-1.0, 1.0]:
		_cylinder(_head, 0.065, 1.1, Vector3(side * 0.12, 0, -0.91), armor)
	for z: float in [-0.48, -0.61, -0.74, -1.31]:
		_cylinder(_head, 0.155, 0.06, Vector3(0, 0, z), armor)
	muzzle.name = "Muzzle"
	muzzle.position.z = -1.42
	muzzle.light_color = TINT
	muzzle.light_energy = 0.0
	_head.add_child(muzzle)
	_orb.mesh = SphereMesh.new()
	_orb.material_override = _energy
	_orb.visible = false
	muzzle.add_child(_orb)


func _cylinder(parent: Node3D, radius: float, length_m: float, offset: Vector3, mat: Material) -> void:
	var part: MeshInstance3D = MeshInstance3D.new()
	var cylinder: CylinderMesh = CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = length_m
	part.mesh = cylinder
	part.material_override = mat
	part.position = offset
	if parent == _head:
		part.rotation.x = PI * 0.5
	parent.add_child(part)


func track(target: Vector3) -> void:
	var direction: Vector3 = to_local(target)
	if not direction.is_zero_approx():
		var up: Vector3 = Vector3.RIGHT if absf(direction.normalized().y) > 0.99 else Vector3.UP
		_head.basis = Basis.looking_at(direction, up)


func illuminate(power: float, delta: float, settings: Dictionary) -> void:
	_flash = maxf(0.0, _flash - delta)
	_orb.visible = power > 0.0
	_orb.scale = Vector3.ONE * lerpf(0.08, 0.45, power)
	_energy.emission_energy_multiplier = lerpf(0.6, 6.0, power)
	muzzle.light_energy = float(settings.flash_energy) * maxf(power * 0.16, _flash / float(settings.flash_seconds))


func flash(seconds: float) -> void:
	_flash = seconds
