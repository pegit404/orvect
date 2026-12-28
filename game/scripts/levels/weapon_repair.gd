extends Node3D
## 場 06 暫定演出，由機庫新增 Node3D 並傳入 FixedCamera。
## ember_aft_turret 含 DeckSocket、Riser、Turntable、Supports、Azimuth、Barrel，保險栓與指示燈固定在轉台上。
signal finished
signal line_shown(text: String)

const MODEL: PackedScene = preload("res://assets/models/ember/ember_aft_turret.glb")
const SOUND: AudioStream = preload("res://assets/audio/calibration.wav")
var active: bool = false
var time: float = 0.0
var _data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/weapon_repair.json"))
var _camera: Camera3D
var _home: Transform3D
var _overview_focus: Vector3
var _offset: float
var _sound: AudioStreamPlayer = AudioStreamPlayer.new()
var _line: int = 0
var _risers: Array[Node3D] = []
var _bases: Array[Node3D] = []
var _barrels: Array[Node3D] = []
var _port_target: Node3D
var _port_sight: Node3D
var _target: Node3D = Node3D.new()
var _sight: Node3D = Node3D.new()
var _arms: Array[Node3D] = []
var _mark: StandardMaterial3D = _ink(Color("ffc254"))


func setup(camera: Camera3D) -> void:
	_camera = camera
	# 兩座共用同一份模型，各自以外斜後方為歸位角。
	for side: float in [1.0, -1.0]:
		var deck: Node3D = MODEL.instantiate() as Node3D
		add_child(deck)
		deck.position = _vec(_data.deck) * Vector3(side, 1, 1)
		var base: Node3D = deck.find_child("Turntable", true, false) as Node3D
		var barrel: Node3D = deck.find_child("Barrel", true, false) as Node3D
		_risers.append(deck.find_child("Riser", true, false) as Node3D)
		for key: String in ["Supports", "Azimuth"]:
			deck.find_child(key, true, false).reparent(base)
		barrel.reparent(base)
		_bases.append(base)
		_barrels.append(barrel)
	add_child(_target)
	_target.position = _vec(_data.floor)
	_target.add_child(_sight)
	_build_projection()
	_port_target = _target.duplicate() as Node3D
	add_child(_port_target)
	_port_target.position.x *= -1.0
	_port_target.scale.x = -1.0
	_port_sight = _port_target.get_child(0) as Node3D
	_sound.stream = SOUND
	add_child(_sound)
	_pose()


func start(overview_focus: Vector3) -> void:
	if active:
		return
	_home = _camera.transform
	_overview_focus = overview_focus
	_offset = _camera.h_offset
	_line = 0
	time = 0.0
	active = true
	_sound.play()
	advance(0.0)


func advance(delta: float) -> void:
	if not active:
		return
	time = minf(time + delta, _data.duration)
	_pose()
	if time >= float(_data.duration):
		active = false
		_sound.stop()
		_camera.transform = _home
		_camera.h_offset = _offset
		finished.emit()
		return
	while _line < _data.lines.size() and time >= float(_data.lines[_line][0]):
		line_shown.emit(_data.lines[_line][1])
		_line += 1
	var wide: float = _ramp("wide") * (1.0 - _ramp("back"))
	var zoom: float = _ramp("zoom") * (1.0 - _ramp("back"))
	var pos: Vector3 = _vec(_data.close).lerp(_vec(_data.high), wide).lerp(_vec(_data.detail), zoom)
	var focus: Vector3 = _vec(_data.focus).lerp(_vec(_data.mid), wide).lerp(_target.position, zoom)
	if time < float(_data.cut[0]) or time >= float(_data.cut[1]):
		pos = _vec(_data.aft_camera)
		focus = _vec(_data.aft_focus)
	else:
		focus.y += _bases[0].position.y * (1.0 - wide)
		pos.y += _bases[0].position.y * (1.0 - wide)
	var weight: float = _ramp("approach") * (1.0 - _ramp("return"))
	_camera.position = _home.origin.lerp(pos, weight)
	_camera.look_at(_overview_focus.lerp(focus, weight))
	_camera.h_offset = _offset * (1.0 - weight)


func skip() -> void:
	if active and time >= float(_data.skip_after):
		advance(_data.duration)


func _pose() -> void:
	var error: Vector3 = _vec(_data.entry).lerp(_vec(_data.miss), _ramp("track")) * (1.0 - _ramp("correct"))
	var turn: float = _ramp("turn") * (1.0 - _ramp("park"))
	var pitch: float = _ramp("dip") * (1.0 - _ramp("lift"))
	for i: int in _bases.size():
		var side: float = 1.0 if i == 0 else -1.0
		var height: float = float(_data.stroke) * _ramp("extend") * (1.0 - _ramp("retract"))
		_risers[i].position.y = height
		_bases[i].position.y = height
		var direction: Vector3 = (_target.position + error) * Vector3(side, 1, 1) - to_local(_barrels[i].global_position)
		var rest: float = -side * deg_to_rad(_data.rest_angle)
		_bases[i].basis = Basis(Vector3.UP, lerp_angle(rest, atan2(-direction.x, -direction.z), turn))
		_barrels[i].basis = Basis(Vector3.RIGHT, atan2(direction.y, Vector2(direction.x, direction.z).length()) * pitch)
	_target.visible = time >= float(_data.dip[0]) and time < float(_data.lift[1])
	_sight.visible = pitch >= 1.0
	_sight.position = error + Vector3.UP * 0.025
	_port_target.visible = _target.visible
	_port_sight.visible = _sight.visible
	_port_sight.position = _sight.position
	var lock: float = _ramp("lock")
	_mark.albedo_color = Color("ffc254").lerp(Color("88ffbd"), lock)
	for i: int in _arms.size():
		_arms[i].position = Vector3.RIGHT.rotated(Vector3.UP, i * PI / 2) * lerpf(0.42, 0.17, lock)
		(_port_sight.get_child(i) as Node3D).position = _arms[i].position


func _build_projection() -> void:
	var cyan: StandardMaterial3D = _ink(Color("57edff"))
	for radius: float in [0.11, 0.62, 1.04]:
		var hoop: TorusMesh = TorusMesh.new()
		hoop.inner_radius = radius - 0.018
		hoop.outer_radius = radius + 0.018
		hoop.rings = 80
		hoop.ring_segments = 6
		hoop.material = cyan
		_mesh(_target, hoop)
	for i: int in 32:
		var angle: float = i * TAU / 32.0
		var tick: Node3D = _bar(_target, Vector3(0.16 if i % 4 == 0 else 0.067, 0.02, 0.026), cyan)
		tick.position = Vector3.RIGHT.rotated(Vector3.UP, angle) * 1.18
		tick.rotation.y = angle
	for i: int in 4:
		var arm: Node3D = _bar(_sight, Vector3(0.33, 0.033, 0.057), _mark)
		arm.rotation.y = i * PI / 2.0
		_arms.append(arm)
	var path: Vector3 = _vec(_data.entry) - _vec(_data.miss)
	for i: int in 10:
		var dash: Node3D = _bar(_target, Vector3(0.032, 0.018, 0.103), cyan)
		dash.position = _vec(_data.miss) + path * (i / 10.0)
		dash.rotation.y = atan2(path.x, path.z)


func _ink(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	return material


func _bar(parent: Node3D, size: Vector3, material: StandardMaterial3D) -> Node3D:
	var shape: BoxMesh = BoxMesh.new()
	shape.size = size
	shape.material = material
	return _mesh(parent, shape)


func _mesh(parent: Node3D, shape: Mesh) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = shape
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


func _ramp(key: String) -> float:
	return smoothstep(_data[key][0], _data[key][1], time)


func _vec(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])
