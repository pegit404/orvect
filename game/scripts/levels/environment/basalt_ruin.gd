extends Node3D
# 掛載於 Node3D。不需要子節點；柱體 (StaticBody3D) 於執行時以固定種子產生。
# 失落文明遺跡：漂浮的六角玄武岩柱群，中央有可飛越的裂隙。

const BeaconLight := preload("res://scripts/levels/environment/beacon_light.gd")

## 飛行場兩翼外移以容納中央迷宮，主選單維持原位。
@export var wing_offset: float = 0.0
@export var rings: int = 5
@export var column_radius: float = 9.0
@export var gap_half_width: float = 15.0
@export var ruin_seed: int = 12
@export var stone_material: Material
## 飛行測試提供含 StationSpindle（MeshInstance3D）的 Blender 模組，主選單保留石柱。
@export var station_module: PackedScene
var _station_mesh: Mesh
var _placements: Array[Transform3D] = []


func _ready() -> void:
	if station_module:
		var model: Node3D = station_module.instantiate() as Node3D
		var spindle: MeshInstance3D = model.find_child("StationSpindle", true, false) as MeshInstance3D
		_station_mesh = spindle.mesh
		model.free()
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = ruin_seed
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Columns"
	add_child(body)
	var spacing: float = column_radius * sqrt(3.0) * 1.03
	for q: int in range(-rings, rings + 1):
		for r: int in range(maxi(-rings, -q - rings), mini(rings, -q + rings) + 1):
			var place: Vector2 = Vector2(q + r * 0.5, r * sqrt(3.0) * 0.5) * spacing
			var falloff: float = 1.0 - place.length() / (spacing * (rings + 1.0))
			var tall: float = lerpf(30.0, 190.0, falloff) * random.randf_range(0.65, 1.15)
			var shift: float = random.randf_range(-14.0, 14.0)
			var missing: bool = random.randf() < 0.1
			if absf(place.x) < gap_half_width + column_radius or missing:
				continue
			_add_column(body, Vector3(place.x + signf(place.x) * wing_offset, shift, place.y), tall)
	if _station_mesh and wing_offset > 0.0:
		# 進出口兩側的裝甲扶壁，中央保留進場與煞停空間。
		for end: float in [-1.0, 1.0]:
			for side: float in [-1.0, 1.0]:
				_add_column(body, Vector3(side * 30, 4, end * 85), 112.0)
				_add_column(body, Vector3(side * 60, -6, end * 85), 83.0)
	if _station_mesh:
		var batch: MultiMesh = MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = _station_mesh
		batch.instance_count = _placements.size()
		for index: int in _placements.size():
			batch.set_instance_transform(index, _placements[index])
		var station: BeaconLight = BeaconLight.new()
		station.name = "StationArmor"
		station.multimesh = batch
		add_child(station)


func _add_column(body: StaticBody3D, at: Vector3, tall: float) -> void:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.radial_segments = 6
	mesh.rings = 0
	mesh.top_radius = column_radius
	mesh.bottom_radius = column_radius * 0.82
	mesh.height = tall
	mesh.material = stone_material
	if _station_mesh:
		# 六角面每次轉一個面，沿用原始柱群尺寸與碰撞，無需額外抽取亂數。
		var size: Vector3 = _station_mesh.get_aabb().size
		var width: float = column_radius * 2.0 / size.z
		var rotation_step: float = (_placements.size() % 6) * TAU / 6.0
		var basis_axes: Basis = Basis(Vector3.UP, rotation_step).scaled(Vector3(width, tall / size.y, width))
		_placements.append(Transform3D(basis_axes, at))
	else:
		var visual: MeshInstance3D = MeshInstance3D.new()
		visual.mesh = mesh
		visual.position = at
		body.add_child(visual)
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = mesh.create_convex_shape()
	collider.position = at
	body.add_child(collider)
