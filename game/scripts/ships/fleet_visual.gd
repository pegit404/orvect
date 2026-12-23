extends Node3D
# Ship/Visual/ShipModel (Node3D), no required children.
const MODEL: PackedScene = preload("res://assets/models/ember/ember_flight.glb")
var current: Node3D

func _ready() -> void:
	current = MODEL.instantiate() as Node3D
	add_child(current)
	FleetStyle.apply(current)
	var bounds: AABB
	var inverse: Transform3D = global_transform.affine_inverse()
	var first: bool = true
	for node: Node in current.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh.name.begins_with("Exhaust_"):
			continue  # 尾焰不參與船身尺寸與置中。
		var box: AABB = (inverse * mesh.global_transform) * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	var factor: float = minf(3.9 / bounds.size.x, 4.2 / bounds.size.z)
	current.position = (current.position - bounds.get_center()) * factor
	current.scale *= factor
	print("Flight model: ", current.name, " ", bounds.size * factor)

