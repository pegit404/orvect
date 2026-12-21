extends StaticBody3D
# 掛載於 StaticBody3D。不需要子節點；桁架於執行時產生，沿本地 X 軸延伸。
# 人類留下的工業探勘桁架。碰撞使用單一方塊，不模擬桁架間隙。

@export var bays: int = 14
@export var bay_length: float = 7.0
@export var width: float = 6.0
@export var beam: float = 0.45
@export var frame_material: Material
@export var lamp_material: Material


func _ready() -> void:
	var length: float = bays * bay_length
	var half: float = width * 0.5
	var beams: Array[Transform3D] = []
	var lamps: Array[Transform3D] = []
	var corners: Array[Vector3] = [Vector3(0, half, half), Vector3(0, half, -half), Vector3(0, -half, -half), Vector3(0, -half, half)]
	for side: int in range(4):
		var a: Vector3 = corners[side]
		var b: Vector3 = corners[(side + 1) % 4]
		beams.append(_between(a - Vector3.RIGHT * length * 0.5, a + Vector3.RIGHT * length * 0.5, 1.4))
		for bay: int in range(bays + 1):
			var x: Vector3 = Vector3.RIGHT * (bay * bay_length - length * 0.5)
			beams.append(_between(a + x, b + x, 1.0))
			if bay < bays:
				beams.append(_between(a + x, b + x + Vector3.RIGHT * bay_length, 0.7))
			if side == 0 and bay % 4 == 0:
				lamps.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.9), a + x + Vector3.UP * 0.6))
	_add_boxes(beams, frame_material)
	_add_boxes(lamps, lamp_material)
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(length, width + beam, width + beam)
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = box
	add_child(collider)


func _between(from: Vector3, to: Vector3, thickness: float) -> Transform3D:
	var direction: Vector3 = (to - from).normalized()
	var up: Vector3 = Vector3.UP if absf(direction.y) < 0.9 else Vector3.RIGHT
	var orientation: Basis = Basis.looking_at(direction, up)
	var size: Vector3 = Vector3(beam * thickness, beam * thickness, from.distance_to(to))
	return Transform3D(orientation * Basis.from_scale(size), (from + to) * 0.5)


func _add_boxes(items: Array[Transform3D], material: Material) -> void:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.material = material
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = items.size()
	for index: int in range(items.size()):
		multi.set_instance_transform(index, items[index])
	var visual: MultiMeshInstance3D = MultiMeshInstance3D.new()
	visual.multimesh = multi
	add_child(visual)
