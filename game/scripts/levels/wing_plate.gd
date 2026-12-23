extends Node3D
## 餘燼號左翼印有 EMBER 的外板：載入時從左翼模型拆出來，讓它可以被取下與更換。
## 掛載於 Node3D，由 hull_repair.gd 建立並放在機庫原點；不需要預先放好的子節點。
## 外板範圍來自 data/prologue.json 的 hull_repair.plate；模型重新匯出後若外形有變要再確認。

## 舊外板比新外板暗，看得出是不同的一塊。
const OLD_TINT: Color = Color(0.6, 0.52, 0.47)

const CIRCUIT_BAY: PackedScene = preload("res://assets/models/ember/wing_circuit_bay.glb")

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
		_add_surface(body, arrays, _cut_opening(arrays, body_indices), material)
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


## Blender 電路艙固定在翼面下，斜率和拆板共用同一平面。
func _build_frame() -> void:
	var bay: Node3D = CIRCUIT_BAY.instantiate() as Node3D
	bay.name = "WingCircuitBay"
	add_child(bay)
	var plane: Array = _data["plane"]
	var center: Array = _data["bay_center"]
	bay.transform = Transform3D(Basis(Vector3(1, plane[0], 0), Vector3.UP, Vector3(0, plane[1], 1)),
			point_at(center[0], center[1], 0.0))


## 只在機庫的翼面副本挖出六邊形凹槽。逐面保留外側多邊形，底層裝甲不切。
func _opening_planes() -> Array[Plane]:
	var center: Array = _data["bay_center"]
	var origin: Vector2 = Vector2(center[0], center[1])
	var planes: Array[Plane] = []
	for i: int in _outline.size():
		var a: Vector2 = _outline[i]
		var edge: Vector2 = _outline[(i + 1) % _outline.size()] - a
		var normal: Vector2 = edge.orthogonal().normalized()
		var p: Vector2 = origin.lerp(a, _data["bay_scale"])
		planes.append(Plane(Vector3(normal.x, 0, normal.y), normal.dot(p)))
	var tilt: Array = _data["plane"]
	var down: Vector3 = Vector3(tilt[0], -1, tilt[1]).normalized()
	planes.push_front(Plane(down, point_at(origin.x, origin.y, -float(_data["bay_depth"]))))
	return planes


func _cut_opening(arrays: Array, indices: PackedInt32Array) -> PackedInt32Array:
	var planes: Array[Plane] = _opening_planes()
	var placed: PackedVector3Array = _home * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var result: PackedInt32Array = PackedInt32Array()
	for i: int in range(0, indices.size(), 3):
		var a: int = indices[i]
		var b: int = indices[i + 1]
		var c: int = indices[i + 2]
		var outside: bool = false
		for plane: Plane in planes:
			if plane.is_point_over(placed[a]) and plane.is_point_over(placed[b]) and plane.is_point_over(placed[c]):
				outside = true
				break
		if outside:
			result.append(a)
			result.append(b)
			result.append(c)
			continue
		var polygon: PackedInt32Array = PackedInt32Array([a, b, c])
		for plane: Plane in planes:
			if polygon.size() < 3:
				break
			var keep: PackedInt32Array = PackedInt32Array()
			var inside: PackedInt32Array = PackedInt32Array()
			var prev: int = polygon[-1]
			var d0: float = plane.distance_to(placed[prev])
			for curr: int in polygon:
				var d1: float = plane.distance_to(placed[curr])
				if (d0 > 0) != (d1 > 0):
					var t: float = d0 / (d0 - d1)
					var idx: int = placed.size()
					placed.append(placed[prev].lerp(placed[curr], t))
					_split_edge(arrays, prev, curr, t)
					keep.append(idx)
					inside.append(idx)
				if d1 > 0:
					keep.append(curr)
				else:
					inside.append(curr)
				prev = curr
				d0 = d1
			for j: int in range(2, keep.size()):
				result.append(keep[0])
				result.append(keep[j - 1])
				result.append(keep[j])
			polygon = inside
	return result


## 保留原網格的法線、切線及兩組貼圖座標，避免切口外材質變形。
func _split_edge(arrays: Array, a: int, b: int, t: float) -> void:
	for channel: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR]:
		if arrays[channel] != null:
			arrays[channel].append(arrays[channel][a].lerp(arrays[channel][b], t))
	if arrays[Mesh.ARRAY_TANGENT] != null:
		var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		for k: int in 4:
			tangents.append(lerpf(tangents[4 * a + k], tangents[4 * b + k], t))
