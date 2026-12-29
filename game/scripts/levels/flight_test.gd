extends Node3D
## 飛行測試場（A1.4）。掛載於 Node3D。處理滑鼠鎖定，需子節點 Sun（DirectionalLight3D）、Planet/MeshInstance3D 、Ship、Laser（Node3D）、BasaltRuin/Maze/GeneratedMaze/PatrolDrone、FlightHud/Radar（Control）、FlightHud/EscapeStatus、Transmission/Subtitle（Label）與 PauseMenu；場景內容在 flight_test.tscn。
## 迷宮內使用站體的局部水平面。


const StationLayout := preload("res://scripts/core/station_layout.gd")

@onready var _status: Label = $FlightHud/EscapeStatus
const VoicePlayer := preload("res://scripts/ui/ai_voice.gd")
@onready var _subtitle: Label = $Transmission/Subtitle
var _speaker: VoicePlayer = VoicePlayer.new()
var _transmission: String = ""
var _last_second: int = -1
var _subtitle_left: float = 0.0
var _layout: StationLayout
var _result_age: float = 0.0
var _previous_taa: bool


func _ready() -> void:
	add_child(_speaker)
	$FlightHud/Radar.connect(&"return_notice", _announce_return)
	_previous_taa = get_viewport().use_taa
	get_viewport().use_taa = true
	# 星球夜面燈網與輪廓高光共用恆星的實際入射方向。
	var planet: MeshInstance3D = $Planet/MeshInstance3D
	var sun: DirectionalLight3D = $Sun
	var surface: ShaderMaterial = planet.get_active_material(0).duplicate() as ShaderMaterial
	surface.set_shader_parameter("sun_direction", planet.global_basis.inverse() * sun.global_basis.z)
	planet.material_override = surface
	var maze: Node3D = $BasaltRuin/Maze
	var layout: StationLayout = maze.get("layout")
	_layout = layout
	_layout.next_core_located.connect(_announce_core)
	var drone: Node = maze.get_node("GeneratedMaze/PatrolDrone")
	drone.connect(&"detected", _warn_drone)
	drone.connect(&"destroyed", _clear_drone_warning)
	var ship: Ship = $Ship
	ship.maze_frame = maze.global_transform
	ship.maze_half_size = Vector3(layout.size) * layout.cell_size * 0.5


func _announce_return(key: String) -> void:
	if key.is_empty():
		if _transmission.begins_with("return_"):
			_speaker.stop()
			_subtitle.hide()
			_transmission = ""
		return
	if _layout.escape == StationLayout.Escape.WAITING and (not _subtitle.visible or _transmission.begins_with("return_")):
		_transmit(key)


func _warn_drone() -> void:
	# 緊急撤離及核心指引優先，戰鬥鎖定框仍會獨立顯示。
	if _layout.escape == StationLayout.Escape.WAITING and (not _subtitle.visible or _transmission.begins_with("return_")):
		_transmit("drone_inbound")


func _clear_drone_warning() -> void:
	if _transmission == "drone_inbound":
		_speaker.stop()
		_subtitle.hide()
		_transmission = ""


func _announce_core(target: Vector3i) -> void:
	var key: String = "core_deck_%d" % (target.y + 1)
	if VoicePlayer.DATA.data.lines.has(key):
		_transmit(key)


func _transmit(key: String) -> void:
	_transmission = key
	var line: Array = VoicePlayer.DATA.data.lines[key]
	_subtitle.text = "艦載 AI　" + str(line[1])
	_subtitle.show()
	_subtitle_left = float(VoicePlayer.DATA.data.subtitle_seconds)
	_speaker.say(key)


func _physics_process(delta: float) -> void:
	if _subtitle.visible:
		_subtitle_left -= delta
		if _subtitle_left <= 0.0:
			_subtitle.hide()
	if _layout.escape == StationLayout.Escape.WAITING:
		return
	var settings: Dictionary = StationLayout.CONFIG.data.evacuation
	_status.show()
	if _layout.escape == StationLayout.Escape.RUNNING:
		var seconds: int = ceili(_layout.seconds_left)
		if _last_second < 0:
			_transmit("start")
		elif seconds != _last_second and VoicePlayer.DATA.data.lines.has(str(seconds)):
			_transmit(str(seconds))
		_last_second = seconds
		_status.text = "緊急撤離   %02d:%02d" % [floori(seconds / 60.0), seconds % 60]
		var urgent: bool = _layout.seconds_left <= float(settings.urgent_seconds)
		var pulse: float = 0.5 + 0.5 * cos(_layout.seconds_left * TAU)
		_status.modulate = Color("ff6154").lerp(Color.WHITE, pulse if urgent else pulse * 0.35)
		return
	var success: bool = _layout.escape == StationLayout.Escape.SUCCESS
	_status.text = "撤離成功" if success else "撤離超時 · 出口仍開放"
	_status.modulate = Color("65ffd1") if success else Color("ff7766")
	if _result_age == 0.0:
		_transmit("success" if success else "timeout")
	_result_age += delta
	if _result_age >= float(settings.result_seconds):
		_subtitle.hide()
		_status.hide()
		set_physics_process(false)


func _exit_tree() -> void:
	get_viewport().use_taa = _previous_taa


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_EXIT_TREE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	var captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseButton and event.is_pressed() and not captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("fire_laser"):
		$Laser.request_shot()
		get_viewport().set_input_as_handled()
	elif event.is_action("charge_cannon"):
		$Laser.set_charging(event.is_pressed())
		get_viewport().set_input_as_handled()
