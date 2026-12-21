class_name Interactor
extends Node3D
# 掛載於 Node3D，父節點必須是 Ship。
# 必要子節點：DetectionArea (Area3D，含 CollisionShape3D)、HoldPoint (Marker3D)。
# F 綁定，再按一次放下貨箱或收納核心。
signal picked_up(item_name: String)

var snap_radius_ratio: float = 0.0
var pull_gain: float = 0.0
var max_pull_speed: float = 0.0

@onready var area: Area3D = $DetectionArea
@onready var hold_point: Marker3D = $HoldPoint
@onready var ship: Ship = get_parent() as Ship

var target: RigidBody3D
var held: RigidBody3D
var collected: int = 0


## 數值來自 data/ship_stats.json 的 interaction。
func configure(data: Dictionary) -> void:
	snap_radius_ratio = float(data["snap_radius_ratio"])
	pull_gain = float(data["pull_gain"])
	max_pull_speed = float(data["max_pull_speed"])


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(held) or held.is_queued_for_deletion():
		held = null
	target = held if held != null else _find_target()
	if ship.is_operable() and Input.is_action_just_pressed("interact"):
		if held != null:
			var item: RigidBody3D = held
			drop()
			if get_info(item).can_pick_up:
				_pick_up(item)
		elif target != null:
			_grab(target)
	if held != null:
		var pull: Vector3 = (hold_point.global_position - held.global_position) * pull_gain
		held.linear_velocity = ship.velocity + pull.limit_length(max_pull_speed)


func drop() -> void:
	_release_held()
	target = null


func get_info(body: Node) -> Interactable:
	return body.get_node_or_null("Interactable") as Interactable


func _find_target() -> RigidBody3D:
	var camera: Camera3D = ship.camera_rig.camera
	var screen: Rect2 = get_viewport().get_visible_rect()
	var best: RigidBody3D = null
	var radius: float = screen.size.y * snap_radius_ratio
	var best_score: float = radius
	for body: Node3D in area.get_overlapping_bodies():
		if not body is RigidBody3D or body.is_queued_for_deletion():
			continue
		var info: Interactable = get_info(body)
		if info == null or not (info.can_pick_up or info.can_grab):
			continue
		if camera.is_position_behind(body.global_position):
			continue
		var point: Vector2 = camera.unproject_position(body.global_position)
		var distance: float = point.distance_to(screen.get_center())
		if distance > radius or not screen.has_point(point):
			continue
		# 接近同分時保留原目標，避免準星在相鄰物件之間閃動。
		var score: float = distance - (radius * 0.10 if body == target else 0.0)
		if score <= best_score:
			best_score = score
			best = body as RigidBody3D
	return best


func _grab(body: RigidBody3D) -> void:
	held = body
	held.sleeping = false
	# 抓取期間不與星艦碰撞，避免推動星艦。
	ship.add_collision_exception_with(held)
	held.add_collision_exception_with(ship)


func _release_held() -> void:
	if is_instance_valid(held):
		var body: RigidBody3D = held
		body.linear_velocity = ship.velocity
		get_tree().create_timer(0.5, false, true).timeout.connect(_restore_collision.bind(body.get_instance_id()))
	held = null


func _restore_collision(body_id: int) -> void:
	var body: RigidBody3D = instance_from_id(body_id) as RigidBody3D
	if body != null and body != held:
		ship.remove_collision_exception_with(body)
		body.remove_collision_exception_with(ship)


func _pick_up(body: RigidBody3D) -> void:
	collected += 1
	picked_up.emit(get_info(body).display_name)
	target = null
	body.queue_free()
