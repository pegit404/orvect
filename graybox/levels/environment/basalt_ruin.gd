extends Node3D
# 掛載於 Node3D。不需要子節點；柱體 (StaticBody3D) 於執行時以固定種子產生。
# 失落文明遺跡：漂浮的六角玄武岩柱群，中央有可飛越的裂隙。

@export var rings: int = 5
@export var column_radius: float = 9.0
@export var gap_half_width: float = 15.0
@export var ruin_seed: int = 12
@export var stone_material: Material


func _ready() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = ruin_seed
	var body: StaticBody3D = StaticBody3D.new()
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
			_add_column(body, Vector3(place.x, shift, place.y), tall)


func _add_column(body: StaticBody3D, at: Vector3, tall: float) -> void:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.radial_segments = 6
	mesh.rings = 0
	mesh.top_radius = column_radius
	mesh.bottom_radius = column_radius * 0.82
	mesh.height = tall
	mesh.material = stone_material
	var visual: MeshInstance3D = MeshInstance3D.new()
	visual.mesh = mesh
	visual.position = at
	body.add_child(visual)
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = mesh.create_convex_shape()
	collider.position = at
	body.add_child(collider)
