extends "res://scripts/levels/environment/maze_sentry.gd"
## 掛在 GeneratedMaze/PatrolDrone（StaticBody3D），自行建立機翼、鎖定提示與護盾補給。
## 由 StationMaze 指定 Ship 和兩個相鄰的巡邏點。只用視線判定，不阻擋飛行。
signal detected
signal destroyed

const Wreck := preload("res://scripts/levels/environment/drone_wreck.gd")
var _alert_left: float = 0.0
var start: Vector3
var end: Vector3
var _outbound: bool = true
var _drop: Node3D


func _ready() -> void:
	settings = CONFIG.data.drone
	armor = int(settings.armor)
	position = start
	_unit = "無人機"
	super._ready()
	_head.scale = Vector3.ONE * 0.68
	_display.offset_top += 46.0
	_display.offset_bottom += 46.0


func _mount(steel: Material, graphite: Material) -> void:
	var amber: StandardMaterial3D = StandardMaterial3D.new()
	amber.albedo_color = Color("d07620")
	amber.metallic = 0.6
	for side: float in [-1.0, 1.0]:
		_box(_head, Vector3(side * 2.5, 0, 0), Vector3(2.8, 0.45, 0.96), steel).rotation.z = side * 0.26
		for row: float in [-1.0, 1.0]:
			var wing: Node3D = Node3D.new()
			_head.add_child(wing)
			wing.position = Vector3(side * 3.1, row * 1.05, 0)
			wing.rotation.z = side * row * 0.43
			_box(wing, Vector3.ZERO, Vector3(0.6, 2.36, 1.8), graphite)
			_box(wing, Vector3(side * 0.35, 0, 0), Vector3(0.18, 2.15, 1.35), amber)
			_box(wing, Vector3(0, 0, -0.92), Vector3(0.23, 1.8, 0.08), _lamp)
			_box(wing, Vector3(0, 0, 0.96), Vector3(0.36, 1.3, 0.15), _lamp)


func _physics_process(delta: float) -> void:
	if state == State.DISABLED:
		_drop.rotate_y(delta)
		if is_instance_valid(ship) and ship.is_operable() and global_position.distance_to(ship.global_position) <= float(settings.pickup_m) and _trace(ship.global_position, 5).is_empty():
			ship.hull.shield += float(settings.shield)
			queue_free()
		return
	# 預警後停在發射位置，保留砲塔原有的側移閃避時間。
	if state != State.IDLE:
		super._physics_process(delta)
		return
	if not _has_target():
		_alert_left = maxf(0.0, _alert_left - delta)
		_display.hide()
		var destination: Vector3 = end if _outbound else start
		position = position.move_toward(destination, float(settings.patrol_speed) * delta)
		if position.is_equal_approx(destination):
			_outbound = not _outbound
		else:
			_face(get_parent_node_3d().to_global(destination))
		return
	if _alert_left <= 0.0:
		detected.emit()
	_alert_left = float(settings.alert_reset_seconds)
	var distance: float = global_position.distance_to(ship.global_position)
	if distance < 0.01:
		return
	_face(ship.global_position)
	if distance > float(settings.attack_m):
		# 追擊限於相通的兩格內，避開四周牆面和相鄰井道。
		var limit: Vector3 = Vector3.ONE * float(settings.leash_m)
		var target: Vector3 = get_parent_node_3d().to_local(ship.global_position)
		var goal: Vector3 = target.clamp(start.min(end) - limit, start.max(end) + limit)
		var next: Vector3 = position.move_toward(goal, float(settings.chase_speed) * delta)
		if not next.is_equal_approx(position):
			position = next
			_display.text = "無人機追擊　左鍵射擊"
			_display.show()
			return
		# 超出巡邏區且未進入射程時只允許玩家反擊。
		_display.hide()
		return
	super._physics_process(delta)


func _face(target: Vector3) -> void:
	var direction: Vector3 = global_position.direction_to(target)
	var up: Vector3 = global_basis.y if absf(direction.dot(global_basis.y)) < 0.98 else global_basis.z
	_head.look_at(target, up)


func _disable() -> void:
	destroyed.emit()
	var wreck: Wreck = Wreck.new()
	wreck.name = "DroneWreck"
	get_parent().add_child(wreck)
	wreck.explode(_head, settings.wreck)
	_head.hide()
	_display.hide()
	_drop = Node3D.new()
	add_child(_drop)
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	glow.emission_enabled = true
	glow.emission = Color(0.02, 1.0, 0.48)
	glow.emission_energy_multiplier = 3.0
	_box(_drop, Vector3.ZERO, Vector3(1.55, 0.42, 0.42), glow)
	_box(_drop, Vector3.ZERO, Vector3(0.42, 1.55, 0.42), glow)
	_box(_drop, Vector3.ZERO, Vector3(0.42, 0.42, 1.55), glow)
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = 1.1
	ring.outer_radius = 1.22
	ring.material = glow
	var halo: MeshInstance3D = MeshInstance3D.new()
	halo.mesh = ring
	halo.rotation.x = 0.9
	_drop.add_child(halo)
	var label: Label3D = Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.text = "靠近回收　護盾 +%d" % int(settings.shield)
	label.position.y = 1.9
	label.pixel_size = 0.018
	add_child(label)
