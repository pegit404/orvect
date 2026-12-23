extends SubViewport
## 暫定地圖展示比例及自轉速度，與航行規則無關。掛載於 Planets，需 Camera3D 子節點。
const SURFACE: Shader = preload("res://assets/shaders/map_planet.gdshader")
const COLORS: Dictionary = {
	"earth": Color("62bce1"), "moon": Color("d8dbde"), "mars": Color("de7457"),
	"jupiter": Color("e4af83"), "saturn": Color("e9cf94"),
	"uranus": Color("89dbda"), "neptune": Color("6089ed")
}
const RADII: Dictionary = {"moon": 0.115, "mars": 0.17, "jupiter": 0.285, "saturn": 0.225}
var bodies: Array[MeshInstance3D] = []


func _ready() -> void:
	var points: Array = GameState.rules.waypoints
	($Camera3D as Camera3D).size = float(points.size())
	var sphere: SphereMesh = SphereMesh.new()
	for index: int in range(points.size()):
		var id: String = points[index].id
		var axis: Node3D = Node3D.new()
		add_child(axis)
		axis.position.x = index - (points.size() - 1) * 0.5
		axis.rotation = Vector3(0.28, 0, 0.32 if id == "saturn" else -0.18)
		var body: MeshInstance3D = MeshInstance3D.new()
		axis.add_child(body)
		body.mesh = sphere
		body.scale = Vector3.ONE * float(RADII.get(id, 0.205)) * 2.0
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = SURFACE
		material.set_shader_parameter("tint", COLORS.get(id, Color.WHITE))
		material.set_shader_parameter("ocean", id == "earth")
		material.set_shader_parameter("gas_giant", id in ["jupiter", "saturn", "uranus", "neptune"])
		body.material_override = material
		bodies.append(body)
		if id == "saturn":
			_add_ring(axis, 0.28, 0.365, Color("ddbe8e"))
			_add_ring(axis, 0.38, 0.407, Color("948369"))


func _add_ring(axis: Node3D, inner: float, outer: float, tint: Color) -> void:
	var ring: MeshInstance3D = MeshInstance3D.new()
	var mesh: TorusMesh = TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = tint
	ring.mesh = mesh
	ring.material_override = material
	ring.scale.y = 0.07
	axis.add_child(ring)


func _process(delta: float) -> void:
	for index: int in range(bodies.size()):
		bodies[index].rotate_y(delta * (0.21 + index * 0.045))
