extends Node3D
## 餘燼號左翼印有 EMBER 的外板：載入時從左翼模型拆出來，讓它可以被取下與更換。
## 掛載於 Node3D，由 hull_repair.gd 建立並放在機庫原點；不需要預先放好的子節點。
## 外板範圍來自 data/prologue.json 的 hull_repair.plate；模型重新匯出後若外形有變要再確認。

## 舊外板比新外板暗，看得出是不同的一塊。
const OLD_TINT: Color = Color(0.6, 0.52, 0.47)

var plate: MeshInstance3D
var _data: Dictionary
var _outline: PackedVector2Array
var _bounds: Rect2
var _home: Transform3D
var _old_materials: Array[Material] = []


func setup(data: Dictionary, wings: MeshInstance3D) -> void:
	_data = data
	for corner: Array in _data["outline"]:
		_outline.append(Vector2(float(corner[0]), float(corner[1])))
	_bounds = Rect2(_outline[0], Vector2.ZERO)
	for corner: Vector2 in _outline:
		_bounds = _bounds.expand(corner)
	_home = wings.global_transform
	plate = MeshInstance3D.new()
	add_child(plate)
	plate.global_transform = _home
	_split(wings)
	_build_frame()


## 外板原本位置的表面高度，加上 lift。
func point_at(x: float, z: float, lift: float) -> Vector3:
	var plane: Array = _data["plane"]
	return Vector3(x, float(plane[0]) * x + float(plane[1]) * z + float(plane[2]) + lift, z)


func show_old(old: bool) -> void:
	for surface: int in range(_old_materials.size()):
		plate.set_surface_override_material(surface, _old_materials[surface] if old else null)


## change：相對於原本位置的移動；Transform3D.IDENTITY 代表裝好。
func move(change: Transform3D) -> void:
	plate.global_transform = change * _home


## 鬆脫的外板以靠近船身的內緣為軸，外緣翹起。
func loosen(degrees: float) -> void:
	var hinge: Vector3 = point_at(_bounds.end.x, _bounds.get_center().y, 0.0)
	var tilt: Basis = Basis(Vector3.BACK, deg_to_rad(-degrees))
	move(Transform3D(tilt, hinge - tilt * hinge))


func _split(wings: MeshInstance3D) -> void:
	var source: Mesh = wings.mesh
	var body: ArrayMesh = ArrayMesh.new()
	var part: ArrayMesh = ArrayMesh.new()
	for surface: int in range(source.get_surface_count()):
		var material: Material = source.surface_get_material(surface)
		var arrays: Array = source.surface_get_arrays(surface)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var body_indices: PackedInt32Array = PackedInt32Array()
		var part_indices: PackedInt32Array = PackedInt32Array()
		var inside: PackedByteArray = _mark(arrays[Mesh.ARRAY_VERTEX], material)
		if inside.is_empty():
			body_indices = indices
		else:
			for i: int in range(0, indices.size(), 3):
				var whole: bool = inside[indices[i]] and inside[indices[i + 1]] and inside[indices[i + 2]]
				for corner: int in range(i, i + 3):
					if whole:
						part_indices.append(indices[corner])
					else:
						body_indices.append(indices[corner])
		_add_surface(body, arrays, body_indices, material)
		if not part_indices.is_empty():
			_add_surface(part, arrays, part_indices, material)
	if part.get_surface_count() == 0:
		push_warning("左翼模型裡找不到 EMBER 外板，換板演出會少了外板")
		return
	wings.mesh = body
	plate.mesh = part
	for surface: int in range(part.get_surface_count()):
		var worn: BaseMaterial3D = part.surface_get_material(surface).duplicate() as BaseMaterial3D
		worn.albedo_color *= OLD_TINT
		_old_materials.append(worn)


## 標出在外板範圍內的頂點；一個都沒有時回傳空陣列。
func _mark(vertices: PackedVector3Array, material: Material) -> PackedByteArray:
	var is_skin: bool = material != null and material.resource_name.begins_with(str(_data["skin_material"]))
	var lowest: float = float(_data["skin_min"] if is_skin else _data["detail_min"])
	var marks: PackedByteArray = PackedByteArray()
	marks.resize(vertices.size())
	var found: bool = false
	var placed: PackedVector3Array = _home * vertices
	for i: int in range(placed.size()):
		var spot: Vector2 = Vector2(placed[i].x, placed[i].z)
		if not _bounds.has_point(spot) or placed[i].y < point_at(spot.x, spot.y, lowest).y:
			continue
		if Geometry2D.is_point_in_polygon(spot, _outline):
			marks[i] = 1
			found = true
	return marks if found else PackedByteArray()


func _add_surface(target: ArrayMesh, arrays: Array, indices: PackedInt32Array, material: Material) -> void:
	if indices.is_empty():
		return
	var copy: Array = arrays.duplicate()
	copy[Mesh.ARRAY_INDEX] = indices
	target.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, copy)
	target.surface_set_material(target.get_surface_count() - 1, material)


## 外板底下的舊肋骨與銅色線束，裝好外板後會被完全蓋住。
func _build_frame() -> void:
	var rust: StandardMaterial3D = StandardMaterial3D.new()
	rust.albedo_color = Color("6e4b3a")
	rust.roughness = 0.85
	rust.metallic = 0.3
	var copper: StandardMaterial3D = StandardMaterial3D.new()
	copper.albedo_color = Color("c9793f")
	copper.roughness = 0.4
	copper.metallic = 0.6
	for rib: Array in _data["ribs"]:
		_add_bar(rib, 0.012, 0.06, rust)
	for wire: Array in _data["wires"]:
		_add_bar(wire, 0.02, 0.05, copper)


## bar：[起點 x, 起點 z, 終點 x, 終點 z, 寬度]。
func _add_bar(bar: Array, lift: float, thickness: float, material: Material) -> void:
	var from: Vector3 = point_at(float(bar[0]), float(bar[1]), lift)
	var to: Vector3 = point_at(float(bar[2]), float(bar[3]), lift)
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(float(bar[4]), thickness, from.distance_to(to))
	box.material = material
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = box
	add_child(node)
	node.position = (from + to) * 0.5
	node.look_at(to)
