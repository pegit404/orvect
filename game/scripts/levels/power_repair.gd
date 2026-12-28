extends Node3D
## 場 04 暫定演出。由機庫建立 Node3D，不需要預設子節點。
## 檢修窗模型含 Needle、Ram、Connector、UpperLatch、LowerLatch，由機庫提供 FixedCamera。
signal finished
signal line_shown(text: String)

const MODEL: PackedScene = preload("res://assets/models/ember/reactor_bus_04.glb")
## 引擎模型包含固定的 Shroud 與獨立轉動的 Turbine。
const ENGINE: PackedScene = preload("res://assets/models/ember/ember_turbine.glb")
const SETTINGS: String = "res://data/power_repair.json"
const SOUND: AudioStream = preload("res://assets/audio/reactor_check.wav")
var active: bool = false
var time: float = 0.0
var _data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS))
var _camera: Camera3D
var _home: Transform3D
var _offset: float
var _panel: Node3D
var _parts: Dictionary[String, Node3D] = {}
var _rest: Dictionary[String, Vector3] = {}
var _lights: Array[OmniLight3D] = []
var _rotors: Array[Node3D] = []
var _sound: AudioStreamPlayer = AudioStreamPlayer.new()
var _line: int = 0


func setup(camera: Camera3D, repaired: bool) -> void:
	_camera = camera
	_panel = MODEL.instantiate() as Node3D
	add_child(_panel)
	_panel.position = _vec(_data.window)
	_panel.rotation_degrees.y = _data.yaw
	for key: String in ["Needle", "Ram", "Connector", "UpperLatch", "LowerLatch"]:
		_parts[key] = _panel.find_child(key, true, false) as Node3D
		_rest[key] = _parts[key].position
	_build_lights()
	for point: Array in _data.rotors:
		_build_rotor(_vec(point))
	_sound.stream = SOUND
	add_child(_sound)
	time = float(_data.duration) if repaired else 0.0
	_pose()


func start() -> void:
	if active:
		return
	_home = _camera.transform
	_offset = _camera.h_offset
	active = true
	_line = 0
	time = 0.0
	_sound.play()
	advance(0.0)


func advance(delta: float) -> void:
	if not active:
		return
	time = minf(time + delta, _data.duration)
	_pose()
	if time >= float(_data.duration):
		_finish()
		return
	while _line < _data.lines.size() and time >= float(_data.lines[_line][0]):
		line_shown.emit(_data.lines[_line][1])
		_line += 1
	var amount: float = _ramp("overview_in") * (1.0 - _ramp("overview_out"))
	var close: Vector3 = _vec(_data.close)
	var focus: Vector3 = _vec(_data.focus)
	if time >= float(_data.rear[0]) and time < float(_data.rear[1]):
		close = _vec(_data.rear_camera).lerp(_vec(_data.rear_end), _ramp("rear"))
		focus = _vec(_data.rear_focus)
	elif time < float(_data.rear[0]):
		close = close.lerp(Vector3(-13, 14, 16), _ramp("track"))
		focus = focus.lerp(Vector3(-4, 6, 8.8), _ramp("track"))
	var target: Transform3D = Transform3D(Basis.looking_at(focus - close), close)
	_camera.transform = _home.interpolate_with(target, amount)
	_camera.h_offset = _offset * (1.0 - amount)


func skip() -> void:
	if active and time >= float(_data.skip_after):
		time = _data.duration
		_pose()
		_finish()


func _finish() -> void:
	active = false
	_sound.stop()
	_camera.transform = _home
	_camera.h_offset = _offset
	finished.emit()


func _pose() -> void:
	var travel: float = float(_data.stroke) * (1.0 - _ramp("contact"))
	_parts.Connector.position = _rest.Connector + Vector3.UP * travel
	_parts.Ram.position = _rest.Ram + Vector3.UP * (travel + float(_data.stroke) * _ramp("withdraw"))
	var gap: float = float(_data.clearance) * (1.0 - _ramp("clamp"))
	_parts.UpperLatch.position = _rest.UpperLatch + Vector3.FORWARD * gap
	_parts.LowerLatch.position = _rest.LowerLatch + Vector3.BACK * gap
	# 接觸瞬間微動，通電後越過穩定刻度再回落。
	var angle: float = float(_data.rest_angle)
	for key: Array in _data.needle_keys:
		angle = lerpf(angle, key[2], smoothstep(key[0], key[1], time))
	_parts.Needle.rotation_degrees.y = angle
	for i: int in _lights.size():
		var at: float = float(_data.lamp_start) + i * float(_data.lamp_delay)
		_lights[i].light_energy = smoothstep(at, at + float(_data.lamp_rise), time)
		_lights[i].visible = time > at
	for i: int in _rotors.size():
		_rotors[i].rotation.y = TAU * float(_data.turns) * _ramp("spin") * (1.0 if i == 0 else -1.0)


func _build_lights() -> void:
	var lamp_mat: StandardMaterial3D = StandardMaterial3D.new()
	lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp_mat.albedo_color = Color("ffb34c")
	var previous: Vector3 = _panel.position + _panel.basis * _vec(_data.outlet)
	for point: Array in _data.lamps:
		var light: OmniLight3D = OmniLight3D.new()
		add_child(light)
		light.position = _vec(point)
		light.light_color = Color("ff983b")
		light.omni_range = 1.35
		_lights.append(light)
		var bead: SphereMesh = SphereMesh.new()
		bead.radius = 0.09
		bead.height = 0.18
		bead.material = lamp_mat
		_mesh(light, bead)
		var pipe: CylinderMesh = CylinderMesh.new()
		pipe.top_radius = 0.056
		pipe.bottom_radius = 0.056
		pipe.height = previous.distance_to(light.position)
		pipe.material = _metal(Color("956342"))
		var body: MeshInstance3D = _mesh(self, pipe)
		body.position = (previous + light.position) * 0.5
		body.quaternion = Quaternion(Vector3.UP, (light.position - previous).normalized())
		previous = light.position
	# 管尾以帶套環的垂直接頭連到引擎殼。
	var socket: CylinderMesh = CylinderMesh.new()
	socket.height = _data.socket_depth
	socket.top_radius = 0.082
	socket.bottom_radius = 0.115
	socket.material = _metal(Color("594a40"))
	_mesh(self, socket).position = previous + Vector3.DOWN * socket.height * 0.5
	var collar: CylinderMesh = CylinderMesh.new()
	collar.top_radius = 0.13
	collar.bottom_radius = 0.13
	collar.height = 0.085
	collar.material = _metal(Color("b1a290"))
	_mesh(self, collar).position = previous + Vector3.DOWN * 0.115


func _build_rotor(center: Vector3) -> void:
	var engine: Node3D = ENGINE.instantiate() as Node3D
	add_child(engine)
	engine.position = center
	engine.rotation.x = PI / 2.0
	_rotors.append(engine.find_child("Turbine", true, false) as Node3D)


func _metal(color: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.65
	return mat


func _mesh(parent: Node3D, shape: Mesh) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = shape
	parent.add_child(node)
	return node


func _ramp(key: String) -> float:
	return smoothstep(_data[key][0], _data[key][1], time)


func _vec(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])
