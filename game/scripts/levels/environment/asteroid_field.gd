extends Node3D
# 掛載於 Node3D。不需要子節點；隕石 (StaticBody3D) 於執行時以固定種子產生。

const Drifter := preload("res://scripts/levels/environment/zero_g_drifter.gd")

@export var drift_radius_limit: float = 0.0
@export var count: int = 45
@export var field_seed: int = 41
@export var inner_radius: float = 45.0
@export var outer_radius: float = 230.0
@export var min_size: float = 3.0
@export var max_size: float = 13.0
@export var rock_material: Material


func _ready() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = field_seed
	for index: int in range(count):
		var direction: Vector3 = Vector3(random.randfn(), random.randfn() * 0.45, random.randfn()).normalized()
		var rock: StaticBody3D = _build_rock(random.randf_range(min_size, max_size), random.randi())
		rock.position = direction * random.randf_range(inner_radius, outer_radius)
		add_child(rock)


func _build_rock(radius: float, noise_seed: int) -> StaticBody3D:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = noise_seed
	noise.frequency = 0.7
	noise.fractal_octaves = 4
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 32
	sphere.rings = 16
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for vertex: Vector3 in sphere.get_faces():
		# 對齊接縫頂點，讓平滑法線不出現裂線。
		var point: Vector3 = vertex.snappedf(0.0001)
		surface.add_vertex(point * radius * (1.0 + 0.8 * noise.get_noise_3dv(point)))
	surface.generate_normals()
	var mesh: ArrayMesh = surface.commit()
	var body: StaticBody3D
	if radius <= drift_radius_limit:
		body = AnimatableBody3D.new()
		var drift: Drifter = Drifter.new()
		drift.name = "ZeroGDrifter"
		drift.min_rotation_speed = 0.5
		drift.max_rotation_speed = 2.0
		body.add_child(drift)
	else:
		body = StaticBody3D.new()
	var visual: MeshInstance3D = MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = rock_material
	body.add_child(visual)
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = mesh.create_convex_shape()
	body.add_child(collider)
	return body
