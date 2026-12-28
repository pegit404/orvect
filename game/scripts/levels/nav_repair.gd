extends Node3D
## 場 05 暫定演出。由機庫建立 Node3D，使用 FixedCamera 與字幕所在的 Control。
## nav_reflector 內含 Plug、ArrayHead、Gripper、Pistons、Shield。雷達畫面在字幕下方繪製。
signal finished
signal line_shown(text: String)

const MODEL: PackedScene = preload("res://assets/models/ember/nav_reflector.glb")
const SOUND: AudioStream = preload("res://assets/audio/nav_scan.wav")
var active: bool = false
var time: float = 0.0
var _data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/nav_repair.json"))
var _camera: Camera3D
var _home: Transform3D
var _offset: float
var _fov: float
var _screen: Control = Control.new()
var _sound: AudioStreamPlayer = AudioStreamPlayer.new()
var _parts: Dictionary[String, Node3D] = {}
var _line: int = 0


func setup(camera: Camera3D, subtitle: Control, repaired: bool) -> void:
	_camera = camera
	var deck: Node3D = MODEL.instantiate() as Node3D
	add_child(deck)
	deck.position = _vec(_data.deck)
	for key: String in ["Plug", "ArrayHead", "Gripper", "Pistons", "Shield"]:
		_parts[key] = deck.find_child(key, true, false) as Node3D
	subtitle.add_sibling(_screen)
	subtitle.get_parent().move_child(_screen, subtitle.get_index())
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.draw.connect(_draw_scan)
	_screen.hide()
	_sound.stream = SOUND
	add_child(_sound)
	time = _data.duration if repaired else 0.0
	_pose()


func start() -> void:
	if active:
		return
	_home = _camera.transform
	_offset = _camera.h_offset
	_fov = _camera.fov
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
		_screen.hide()
		_camera.transform = _home
		_camera.h_offset = _offset
		_camera.fov = _fov
		finished.emit()
		return
	while _line < _data.lines.size() and time >= float(_data.lines[_line][0]):
		line_shown.emit(_data.lines[_line][1])
		_line += 1
	var gate: bool = time >= float(_data.second[0])
	var tool: bool = time >= float(_data.first[1])
	var pos: Vector3 = _vec(_data.gate if gate else (_data.tool if tool else _data.close))
	var target: Vector3 = _vec(_data.gate_focus) if gate else _vec(_data.deck) + Vector3(1.1 if tool else 0.0, _data.focus_height, 0)
	var weight: float = _ramp("approach") * (1.0 - _ramp("return"))
	_camera.transform = _home.interpolate_with(Transform3D(Basis.looking_at(target - pos), pos), weight)
	_camera.h_offset = _offset * (1.0 - weight)
	_camera.fov = lerpf(_fov, _data.gate_fov, weight) if gate else _fov
	_screen.visible = (time >= float(_data.first[0]) and not tool) or (gate and _ramp("fade") < 1.0)
	if _screen.visible:
		_screen.queue_redraw()


func skip() -> void:
	if active and time >= float(_data.skip_after):
		advance(_data.duration)


func _pose() -> void:
	_parts.Plug.position.z = float(_data.stroke) * (1.0 - _ramp("contact"))
	_parts.ArrayHead.position.y = float(_data.lift) * (_ramp("raise") - 1.0)
	var angle: float = 0.0
	for key: Array in _data.yaw:
		angle = lerpf(angle, key[2], smoothstep(key[0], key[1], time))
	_parts.ArrayHead.rotation_degrees.y = angle
	_parts.Shield.position.x = float(_data.travel) * _ramp("slide")
	_parts.Gripper.position.x = float(_data.travel) * (1.0 - _ramp("reach") + _ramp("slide"))
	_parts.Pistons.scale.x = 1.0 - _parts.Gripper.position.x / float(_data.rod_length)


func _draw_scan() -> void:
	var second: bool = time >= float(_data.second[0])
	var phase: float = _progress("second" if second else "first")
	var ink: Color = Color("77ffda")
	var center: Vector2 = _screen.size * 0.5
	var radius: float = center.y * 0.87
	var mask: float = 1.0 - _ramp("reveal")
	_screen.draw_rect(Rect2(Vector2.ZERO, _screen.size), Color(0.002, 0.024, 0.033, mask))
	for ring: int in range(1, 5):
		_screen.draw_arc(center, radius * ring / 4.0, 0, TAU, 128, Color(ink, mask * 0.18), 1.5, true)
	for tick: int in 72:
		var axis: Vector2 = Vector2.RIGHT.rotated(tick * TAU / 72.0)
		_screen.draw_line(center + axis * radius, center + axis * (radius + (12 if tick % 6 == 0 else 5)), Color(ink, mask * 0.6), 2)
	for i: int in 42:
		var sweep: Vector2 = Vector2.UP.rotated(TAU * phase - i * 0.008)
		_screen.draw_line(center, center + sweep * radius, Color(ink, mask * (0.94 if i == 0 else 0.16 * (1.0 - i / 42.0))), 3)
	if not second:
		return
	# 沿真實門框的投影長度描線，淡出儀器底色時保留輪廓。
	var points: PackedVector2Array = []
	var length: float = 0.0
	for vertex: Array in _data.frame:
		var p: Vector2 = _camera.unproject_position(_vec(vertex))
		if not points.is_empty():
			length += points[-1].distance_to(p)
		points.append(p)
	var remaining: float = length * phase
	var alpha: float = 1.0 - _ramp("fade")
	for j: int in range(1, points.size()):
		var a: Vector2 = points[j - 1]
		var b: Vector2 = points[j]
		var end: Vector2 = a.move_toward(b, remaining)
		_screen.draw_line(a, end, Color(ink, alpha * 0.23), 10, true)
		_screen.draw_line(a, end, Color(ink, alpha), 3, true)
		remaining -= a.distance_to(b)
		if remaining <= 0.0:
			_screen.draw_circle(end, 6, Color(ink, alpha))
			break


func _progress(key: String) -> float:
	return clampf(inverse_lerp(_data[key][0], _data[key][1], time), 0.0, 1.0)


func _ramp(key: String) -> float:
	return smoothstep(0.0, 1.0, _progress(key))


func _vec(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])
