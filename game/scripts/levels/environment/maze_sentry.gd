@tool
extends StaticBody3D
## 掛在 GeneratedMaze/Sentry（StaticBody3D）。自建基座、砲頭、瞄準線及碰撞。
## 由 StationMaze 傳入同場景的 Ship，沿用艦體耐久與雙脈衝反擊。

const CONFIG: JSON = preload("res://data/station_maze.json")
enum State { IDLE, WARNING, COOLDOWN, DISABLED }

var ship: Ship
var settings: Dictionary = CONFIG.data.sentry
var state: State = State.IDLE
var armor: int = int(settings.armor)
var _time: float = 0.0
var _direction: Vector3
var _head: Node3D
var _line: MeshInstance3D
var _lamp: StandardMaterial3D
var _display: Label
var _unit: String = "砲塔"


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group(&"pulse_targets")
	set_physics_process(not Engine.is_editor_hint())
	var steel: StandardMaterial3D = StandardMaterial3D.new()
	steel.albedo_color = Color(0.38, 0.42, 0.47)
	steel.metallic = 0.75
	steel.roughness = 0.4
	var graphite: StandardMaterial3D = StandardMaterial3D.new()
	graphite.albedo_color = Color(0.055, 0.065, 0.08)
	_lamp = StandardMaterial3D.new()
	_lamp.albedo_color = Color.BLACK
	_lamp.emission_enabled = true
	_lamp.emission = Color(1.0, 0.035, 0.01)
	_lamp.emission_energy_multiplier = 2.5
	_head = Node3D.new()
	add_child(_head)
	_mount(steel, graphite)
	_box(_head, Vector3.ZERO, Vector3(2.9, 2.4, 2.4), graphite)
	for side: float in [-1.0, 1.0]:
		_box(_head, Vector3(side * 1.34, 0, 0), Vector3(0.74, 1.95, 2.6), steel)
		for row: int in range(-1, 2):
			_box(_head, Vector3(side * 1.34, row * 0.4, -1.32), Vector3(0.48, 0.13, 0.06), _lamp)
	_box(_head, Vector3(0, 0, -1.44), Vector3(1.45, 1.45, 0.54), steel).rotation.z = PI * 0.25
	_box(_head, Vector3(0, 0, -1.8), Vector3(1.13, 1.13, 0.32), graphite).rotation.z = PI * 0.25
	_box(_head, Vector3(0, 0, -2), Vector3(0.74, 0.74, 0.15), _lamp).rotation.z = PI * 0.25
	_line = _box(self, Vector3.ZERO, Vector3.ONE, _lamp)
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.hide()
	if Engine.is_editor_hint():
		return
	# 鎖定訊息不隨砲塔離開鏡頭，避免被艦體或門框泛光遮住。
	var alerts: CanvasLayer = CanvasLayer.new()
	alerts.name = "SentryAlerts"
	add_child(alerts)
	_display = Label.new()
	alerts.add_child(_display)
	_display.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_display.offset_left = -122.0
	_display.offset_right = 122.0
	_display.offset_top = 134.0
	_display.offset_bottom = 174.0
	_display.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_display.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_display.add_theme_font_size_override("font_size", 20)
	var plate: StyleBoxFlat = StyleBoxFlat.new()
	plate.bg_color = Color(0.02, 0.025, 0.035, 0.93)
	plate.border_color = Color.WHITE
	plate.border_width_left = 3
	plate.border_width_right = 3
	_display.add_theme_stylebox_override("normal", plate)
	_display.modulate = Color(1, 0.44, 0.3)
	_display.hide()


func _mount(steel: Material, graphite: Material) -> void:
	add_to_group(&"maze_walls")
	_box(self, Vector3(0, 2.65, 0), Vector3(5, 0.7, 5), graphite)
	_box(self, Vector3(0, 2.18, 0), Vector3(4.4, 0.28, 4.4), steel)
	_box(self, Vector3(0, 1.97, 0), Vector3(4.1, 0.14, 4.1), _lamp)
	_box(self, Vector3(0, 1.45, 0), Vector3(2.2, 1, 2.2), graphite)
	var mount: CollisionShape3D = CollisionShape3D.new()
	var base: BoxShape3D = BoxShape3D.new()
	base.size = Vector3(5, 1.1, 5)
	mount.shape = base
	mount.position.y = 2.45
	add_child(mount)
	var hull: CollisionShape3D = CollisionShape3D.new()
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = 2.1
	hull.shape = sphere
	add_child(hull)


func _box(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	parent.add_child(part)
	return part


func _physics_process(delta: float) -> void:
	_time += delta
	var visible_ship: bool = _has_target()
	if state == State.COOLDOWN:
		if _time >= float(settings.flash_seconds):
			_line.hide()
			_lamp.emission_energy_multiplier = 1.3
		if _time < float(settings.cooldown):
			return
		state = State.IDLE
		_display.hide()
		return
	if not visible_ship:
		state = State.IDLE
		_display.hide()
		_line.hide()
		_lamp.emission_energy_multiplier = 2.5
		return
	if state == State.IDLE:
		state = State.WARNING
		_time = 0.0
		_display.show()
		# 預警開始後固定瞄準方向，玩家可側移避開。
		_direction = global_position.direction_to(ship.global_position)
		var up: Vector3 = global_basis.y if absf(_direction.dot(global_basis.y)) < 0.98 else global_basis.z
		_head.look_at(global_position + _direction, up)
	var end: Vector3 = global_position + _direction * float(settings.range_m)
	var hit: Dictionary = _trace(end)
	var target: Vector3 = hit.get("position", end)
	var firing: bool = _time >= float(settings.warning)
	var width: float = 0.44 if firing else 0.07
	_line.global_transform = Transform3D(_head.global_basis.orthonormalized().scaled_local(Vector3(width, width, global_position.distance_to(target))), global_position.lerp(target, 0.5))
	_line.show()
	_lamp.emission_energy_multiplier = 8.0 if firing else 2.0 + 3.0 * absf(sin(_time * 7.0))
	_display.text = _unit + "鎖定　%.1f 秒" % maxf(0.0, float(settings.warning) - _time)
	if firing:
		state = State.COOLDOWN
		_time = 0.0
		_display.hide()
		if hit.get("collider") == ship:
			ship.hull.take_damage(float(settings.damage))


func _trace(end: Vector3, mask: int = 7) -> Dictionary:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(global_position, end, mask, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)


func _has_target() -> bool:
	if not is_instance_valid(ship) or not ship.is_operable():
		return false
	if global_position.distance_to(ship.global_position) > float(settings.range_m):
		return false
	# 視線只查牆及貨物，避免移動時船身碰撞體更新時差導致預警重新瞄準。
	return _trace(ship.global_position, 5).is_empty()


func in_firing_cone() -> bool:
	var aim: Vector3 = ship.global_position.direction_to(global_position)
	return -ship.global_basis.z.dot(aim) >= cos(deg_to_rad(float(settings.angle_deg)))


func pulse_target() -> Vector3:
	if state != State.DISABLED and _has_target() and in_firing_cone():
		return global_position
	return Vector3.INF


func receive_pulse(damage: int = 1) -> void:
	armor = maxi(0, armor - damage)
	if armor > 0:
		return
	state = State.DISABLED
	_line.hide()
	_lamp.emission_energy_multiplier = 0.0
	_disable()


func _disable() -> void:
	_display.show()
	_display.text = "砲塔已停機"
	_display.modulate = Color(0.35, 1.0, 0.65)
	set_physics_process(false)
	get_tree().create_timer(1.8, false).timeout.connect(_display.hide)
