extends Node3D
## 掛在 FlightTest/Laser（Node3D），無子節點，需同層 Ship/PlasmaFeedback（AudioStreamPlayer3D）與 FlightHud/Root/Crosshair。
## 讀取 Ship/Visual/ShipModel 的折疊模型，左右 03_Turret_* 各需同名前綴的 Turntable/Barrel。
## 光束和命中痕跡都留在場景座標，不跟隨星艦或移動中的敵人。
const WeaponHeat := preload("res://scripts/core/weapon_cooldown.gd")
const Cannon := preload("res://scripts/ships/central_cannon.gd")
const Charge := preload("res://scripts/core/cannon_charge.gd")
const DATA: JSON = preload("res://data/ship_stats.json")
const BEAM: Shader = preload("res://assets/shaders/laser_beam.gdshader")
const Impact := preload("res://scripts/ships/impact_effect_spawner.gd")
@onready var ship: Ship = $"../Ship"
@onready var crosshair: Control = $"../FlightHud/Root/Crosshair"
var settings: Dictionary = DATA.data.laser
var heat: WeaponHeat = WeaponHeat.new(settings.heat)
var cannon: Cannon = Cannon.new()
var _charge: Charge = Charge.new(settings.cannon)
var _power: float = 0.0
var _pending: int = 0
var _impact: Impact = Impact.new(settings)
var _muzzles: Array[OmniLight3D] = []
var _flash_left: float = 0.0
var _selected: Node3D
var _barrels: Array[MeshInstance3D] = []


func _ready() -> void:
	ship.visual.add_child(cannon)
	cannon.muzzle.omni_range = settings.flash_range
	ship.flight_reset.connect(_reset_weapons)
	for side: String in ["Port", "Starboard"]:
		var prefix: String = "03_Turret_" + side
		var path: NodePath = NodePath("%s/%s_Turntable/%s_Barrel" % [prefix, prefix, prefix])
		var barrel: MeshInstance3D = ship.fleet_visual.current.get_node(path) as MeshInstance3D
		_barrels.append(barrel)
		# 鏡片中心位於砲管局部負 Z 軸的最前端。沿用模型的縮放、側傾與翻滾。
		var light: OmniLight3D = OmniLight3D.new()
		light.name = "Muzzle"
		light.position = Vector3(0.0, 0.0, barrel.get_aabb().position.z)
		light.light_color = Color(0.2, 0.7, 1.0)
		light.omni_range = settings.flash_range
		light.light_energy = 0.0
		barrel.add_child(light)
		_muzzles.append(light)


func request_shot() -> void:
	if ship.is_operable() and not get_tree().paused and not heat.locked:
		_pending = 1


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if is_node_ready():
			_cancel_fire()


func set_charging(pressed: bool) -> void:
	if not ship.is_operable() or get_tree().paused or heat.locked or _power > 0.0:
		return
	if pressed:
		_charge.active = true
	elif _charge.active:
		_power = _charge.release()


func _reset_weapons() -> void:
	_cancel_fire()
	heat.reset()


func _cancel_fire() -> void:
	_pending = 0
	_power = 0.0
	_charge.cancel()
	crosshair.set("charge", 0.0)
	cannon.illuminate(0.0, 0.0, settings)


func _physics_process(delta: float) -> void:
	# 蓄力及射擊當幀不散熱，過熱鎖定時自動停火。
	if not _charge.active and _pending == 0 and _power == 0.0:
		heat.advance(delta)
	if _flash_left > 0.0:
		_flash_left = maxf(0.0, _flash_left - delta)
		for light: OmniLight3D in _muzzles:
			light.light_energy = float(settings.flash_energy) * _flash_left / float(settings.flash_seconds)
	if not ship.is_operable():
		_cancel_fire()
		cannon.illuminate(0.0, delta, settings)
		return
	var ratio: float = _charge.advance(delta)
	crosshair.set("charge", ratio)
	cannon.illuminate(ratio, delta, settings)
	var target: Vector3 = _aim()
	if _pending > 0 or _power > 0.0:
		ship.get_node("PlasmaFeedback").fire(ship.to_local(target), lerpf(1.0, settings.cannon.max_kick, _power))
	cannon.track(target)
	for barrel: MeshInstance3D in _barrels:
		_track(barrel, target)
	if _power > 0.0:
		_fire(target, _power)
		_power = 0.0
	elif _pending > 0:
		_pending = 0
		_fire(target)


func _track(barrel: MeshInstance3D, target: Vector3) -> void:
	var table: Node3D = barrel.get_parent_node_3d()
	var mount: Node3D = table.get_parent_node_3d()
	var local: Vector3 = mount.to_local(target) - table.position - barrel.position
	if local.is_zero_approx():
		return
	var horizontal: float = Vector2(local.x, local.z).length()
	if not is_zero_approx(horizontal):
		table.basis = Basis(Vector3.UP, atan2(-local.x, -local.z))
	barrel.basis = Basis(Vector3.RIGHT, atan2(local.y, horizontal))


func _ray(origin: Vector3, end: Vector3) -> Dictionary:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, end, 5, [ship.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)


func _aim() -> Vector3:
	var origin: Vector3 = ship.global_position
	var camera: Camera3D = ship.camera_rig.camera
	var aim: Vector2 = crosshair.get_global_rect().get_center()
	var ray: Vector3 = camera.project_ray_normal(aim)
	var reach: float = settings.range_m
	var end: Vector3 = camera.global_position + ray * (reach + camera.global_position.distance_to(origin))
	var contact: Dictionary = _ray(camera.global_position, end)
	var point: Vector3 = contact.get("position", end)
	if ray.dot(point - origin) <= 0.0:
		point = end
	var target: Vector3 = origin + (point - origin).limit_length(reach)
	_selected = null
	# 環視時以畫面準星為準，避免回吸到艦首的目標。
	if Input.is_action_pressed("free_look"):
		return target
	var best: float = 0.0
	for node: Node in get_tree().get_nodes_in_group(&"pulse_targets"):
		var candidate: Node3D = node as Node3D
		if candidate.get("ship") != ship:
			continue
		var lock: Vector3 = candidate.call("pulse_target")
		if not lock.is_finite():
			continue
		var score: float = ray.dot(camera.global_position.direction_to(lock))
		if score > best or (score == best and origin.distance_squared_to(lock) < origin.distance_squared_to(target)):
			_selected = candidate
			target = lock
			best = score
	return target


func _fire(target: Vector3, power: float = 0.0) -> void:
	var muzzles: Array[OmniLight3D] = _muzzles
	if power > 0.0:
		muzzles = [cannon.muzzle]
		cannon.flash(settings.flash_seconds)
	else:
		_flash_left = settings.flash_seconds
	# 兩側砲口分別檢查遮擋。即使兩束同時命中，一次點擊只結算一次。
	var ends: Array[Vector3] = []
	var reached: bool = false
	var impacts: Array[Vector3] = []
	for muzzle: OmniLight3D in muzzles:
		var start: Vector3 = muzzle.global_position
		var hit: Dictionary = _ray(start, target + start.direction_to(target) * 0.01)
		var point: Vector3 = hit.get("position", target)
		ends.append(point)
		if _selected != null and (hit.is_empty() or hit.collider == _selected):
			reached = true
		elif not hit.is_empty() and not hit.normal.is_zero_approx():
			if not impacts.is_empty() and impacts[0].distance_to(point) < 0.05:
				continue
			impacts.append(point)
			if hit.collider is StaticBody3D:
				_impact.scorch(self, point, hit.normal)
			_impact.sparks(self, point, hit.normal)
	if reached:
		_impact.sparks(self, target, target.direction_to(ship.global_position))
		_selected.call("receive_pulse", _charge.damage(power))
	_beams(ends, muzzles, power)
	heat.fired(power)
	if heat.locked:
		_cancel_fire()


func _beams(ends: Array[Vector3], muzzles: Array[OmniLight3D], power: float) -> void:
	var pair: Node3D = Node3D.new()
	pair.name = "ChargedPulse" if power > 0.0 else "Pulse"
	add_child(pair)
	var duration: float = settings.trail_seconds
	var plasma: ShaderMaterial = ShaderMaterial.new()
	plasma.shader = BEAM
	plasma.set_shader_parameter("duration", duration)
	var width: float = lerpf(settings.width, settings.cannon.max_width, power)
	if power > 0.0:
		plasma.set_shader_parameter("glow_color", Cannon.TINT)
	for i: int in muzzles.size():
		var light: OmniLight3D = muzzles[i]
		var target: Vector3 = ends[i]
		light.light_energy = settings.flash_energy
		var start: Vector3 = light.global_position
		var direction: Vector3 = start.direction_to(target)
		if direction.is_zero_approx():
			continue
		var mesh: QuadMesh = QuadMesh.new()
		mesh.size = Vector2(width, start.distance_to(target))
		mesh.material = plasma
		var beam: MeshInstance3D = MeshInstance3D.new()
		beam.mesh = mesh
		beam.extra_cull_margin = width
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pair.add_child(beam)
		var up: Vector3 = Vector3.UP if absf(direction.y) < 0.99 else Vector3.RIGHT
		var side: Vector3 = direction.cross(up).normalized()
		beam.global_transform = Transform3D(Basis(side, direction, side.cross(direction)), start.lerp(target, 0.5))
	var fade: Tween = pair.create_tween()
	fade.tween_method(func(age: float) -> void: plasma.set_shader_parameter("age", age), 0.0, duration, duration)
	fade.tween_callback(pair.queue_free)
