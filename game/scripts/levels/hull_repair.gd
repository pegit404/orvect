extends Node3D
## 場 03《殘破的艦體》的簡短版演出（暫定）：鏡頭到左翼、機械臂取下舊外板並換上新板、
## 沿邊緣焊接三次、工作燈掃過、回到全景。
## 掛載於 Node3D，由 hangar.gd 建立，不需要預先放好的子節點；外板由 wing_plate.gd 處理，燈光與火花由本腳本產生。
## 機庫模型內必須有 EmberWings，以及 Arm1_Foot、Arm1_Shoulder、Arm1_Elbow、Arm1_Wrist、Arm1_Tool、Arm1_Probe。
## 只負責畫面：修復結果在演出開始前就已存檔，跳過或中途關閉都不影響進度。
## 時間、位置與字幕來自 data/prologue.json 的 hull_repair。

const ArmSolver := preload("res://scripts/core/arm_solver.gd")
const WingPlate := preload("res://scripts/levels/wing_plate.gd")
const JOINTS: Array[String] = ["Shoulder", "Elbow", "Wrist", "Tool"]

signal line_shown(text: String)
signal finished

var active: bool = false
var time: float = 0.0
## 已經亮過幾次焊光。
var weld_count: int = 0

var _data: Dictionary
var _camera: Camera3D
var _anim: AnimationPlayer
var _home_position: Vector3
var _home_target: Vector3
var _home_offset: float
var _wing: WingPlate
var _foot: Node3D
var _probe: Node3D
var _joints: Array[Node3D] = []
## 機械臂原本循環動畫的姿勢；演出期間另外記住，結束時才能平順接回去。
var _idle_pose: Array[Quaternion] = []
var _links: Array[Vector2] = []
## 機械臂經過的各點（轉向、距離、高度），與 arm_path 的時間對應。
var _path: Array[Vector3] = []
var _grip: Vector3
var _grip_yaw: float = 0.0
## 原本動畫裡左側機械臂的藍色掃描光，演出期間隱藏。
var _scan: Array[Node3D] = []
var _line_count: int = 0
var _weld_light: OmniLight3D
var _weld_glow: MeshInstance3D
var _sparks: CPUParticles3D
var _work_light: SpotLight3D
var _contact: OmniLight3D
var _glint: MeshInstance3D


## repaired：船體是否已修復，決定平常看到的是新外板還是翹起的舊外板。
func setup(data: Dictionary, camera: Camera3D, anim: AnimationPlayer, dock: Node3D, repaired: bool) -> void:
	_data = data
	_camera = camera
	_anim = anim
	_build_effects()
	_wing = WingPlate.new()
	add_child(_wing)
	_wing.setup(_data["plate"], dock.find_child("EmberWings", true, false) as MeshInstance3D)
	_setup_contact()
	_setup_arm(dock)
	_rest(repaired)


## home_*：機庫全景的鏡頭位置、注視點與水平偏移，演出結束時回到這裡。
func start(home_position: Vector3, home_target: Vector3, home_offset: float) -> void:
	_home_position = home_position
	_home_target = home_target
	_home_offset = home_offset
	time = 0.0
	weld_count = 0
	_line_count = 0
	_save_idle()
	_rest(false)
	active = true
	_apply()


func advance(delta: float) -> void:
	if not active:
		return
	time += delta
	var lines: Array = _data["lines"]
	while _line_count < lines.size() and time >= float(lines[_line_count]["at"]):
		line_shown.emit(str(lines[_line_count]["text"]))
		_line_count += 1
	var welds: Array = _data["welds"]
	while weld_count < welds.size() and time >= float(welds[weld_count]):
		weld_count += 1
		var spot: Vector3 = _tip_target() - Vector3(0.0, 0.08, 0.0)
		_weld_light.position = spot + Vector3(0.0, 0.5, 0.0)
		_weld_glow.position = spot
		_sparks.position = spot
		_sparks.restart()
	if time >= float(_data["seconds"]):
		_finish()
		return
	# 其他機械臂照常動作；左側機械臂先放回循環動畫的姿勢，再疊上演出的動作。
	_restore_idle()
	_anim.advance(delta)
	_save_idle()
	_apply()


## 開始後的一小段時間不接受跳過，避免連點修復按鈕就直接跳掉。
func can_skip() -> bool:
	return active and time >= float(_data["skip_after"])


func skip() -> void:
	if not can_skip():
		return
	var lines: Array = _data["lines"]
	line_shown.emit(str(lines[lines.size() - 1]["text"]))
	_finish()


func _finish() -> void:
	active = false
	_weld_light.visible = false
	_weld_glow.visible = false
	_work_light.visible = false
	_contact.visible = false
	_sparks.emitting = false
	_restore_idle()
	for node: Node3D in _scan:
		node.visible = true
	_rest(true)
	_aim(0.0)
	finished.emit()


func _apply() -> void:
	_aim(_ramp("camera_in") * (1.0 - _ramp("camera_out")))
	_pose_arm(_ramp("arm_in") * (1.0 - _ramp("arm_out")))
	_pose_plate()
	_update_contact()

	var glow: float = 0.0
	if weld_count > 0:
		var elapsed: float = time - float((_data["welds"] as Array)[weld_count - 1])
		glow = 1.0 - smoothstep(0.0, float(_data["weld_seconds"]), elapsed)
	_weld_light.visible = glow > 0.0
	_weld_light.light_energy = float(_data["weld_energy"]) * glow
	_weld_glow.visible = glow > 0.0
	_weld_glow.scale = Vector3.ONE * maxf(glow, 0.01)

	var sweep: Array = _data["sweep"]
	_work_light.visible = time >= float(sweep[0]) and time <= float(sweep[1])
	if _work_light.visible:
		var ratio: float = inverse_lerp(float(sweep[0]), float(sweep[1]), time)
		_work_light.position = _vector("sweep_from").lerp(_vector("sweep_to"), ratio)
		# 頭尾淡入淡出，避免燈光突然出現。
		_work_light.light_energy = float(_data["sweep_energy"]) * smoothstep(0.0, 0.15, ratio) * (1.0 - smoothstep(0.85, 1.0, ratio))


## 沒有演出時的外板：修好是新板，還沒修是翹起的舊板。
func _rest(repaired: bool) -> void:
	_wing.show_old(not repaired)
	_wing.loosen(0.0 if repaired else float(_data["loose_degrees"]))


func _setup_arm(dock: Node3D) -> void:
	_foot = dock.find_child("Arm1_Foot", true, false) as Node3D
	_probe = dock.find_child("Arm1_Probe", true, false) as Node3D
	for joint: String in JOINTS:
		_joints.append(dock.find_child("Arm1_" + joint, true, false) as Node3D)
	for node_name: String in ["Inspection_1", "Contact_1"]:
		_scan.append(dock.find_child(node_name, true, false) as Node3D)
	for i: int in range(1, _joints.size()):
		_links.append(Vector2(_joints[i].position.x, _joints[i].position.y))
	_links.append(Vector2(_probe.position.x + float(_data["tip"][0]), _probe.position.y + float(_data["tip"][1])))
	for key: Array in _data["arm_path"]:
		_path.append(_to_arm(_wing.point_at(float(key[1]), float(key[3]), float(key[2]))))
	var grip: Array = _data["grip_point"]
	_grip = _wing.point_at(float(grip[0]), float(grip[2]), float(grip[1]))
	_grip_yaw = _to_arm(_grip).x
	_save_idle()


func _to_arm(point: Vector3) -> Vector3:
	return ArmSolver.to_polar(_foot.global_transform.affine_inverse() * point - _joints[0].position)


## 這個時間點工具尖端應該在的位置（轉向、距離、高度）。
func _path_at(seconds: float) -> Vector3:
	var keys: Array = _data["arm_path"]
	for i: int in range(1, keys.size()):
		if seconds < float(keys[i][0]):
			return _path[i - 1].lerp(_path[i], smoothstep(float(keys[i - 1][0]), float(keys[i][0]), seconds))
	return _path[_path.size() - 1]


func _tip_target() -> Vector3:
	return _foot.global_transform * (ArmSolver.from_polar(_path_at(time)) + _joints[0].position)


## 工具尖端目前實際的位置。
func tip_position() -> Vector3:
	return _probe.global_transform * Vector3(float(_data["tip"][0]), float(_data["tip"][1]), 0.0)


## amount：0 是原本的循環動畫，1 是完全照演出的路徑。
func _pose_arm(amount: float) -> void:
	for node: Node3D in _scan:
		node.visible = amount <= 0.0
	var target: Vector3 = _path_at(time)
	var tilt: Array = _data["wrist_tilt"]
	var wrist: float = clampf(inverse_lerp(float(tilt[0]), float(tilt[1]), target.y), 0.0, 1.0) * float(tilt[2])
	var angles: Array[float] = ArmSolver.solve(target, _links, wrist)
	for i: int in range(_joints.size()):
		var pose: Quaternion = Quaternion(Vector3.BACK, angles[i + 1])
		if i == 0:
			pose = Quaternion(Vector3.UP, angles[0]) * pose
		_joints[i].quaternion = _idle_pose[i].slerp(pose, amount)


func _pose_plate() -> void:
	# 換板的瞬間外板在鏡頭外。
	_wing.show_old(time < float(_data["swap_at"]))
	if time < float(_data["grip_at"]):
		_wing.loosen(float(_data["loose_degrees"]) * (1.0 - _ramp("press")))
	elif time < float(_data["release_at"]):
		# 外板跟著工具尖端移動，並隨機械臂一起轉向。
		var turn: Basis = Basis(Vector3.UP, _path_at(time).x - _grip_yaw)
		_wing.move(Transform3D(turn, _tip_target() - turn * _grip))
	else:
		_wing.move(Transform3D.IDENTITY)


func _save_idle() -> void:
	_idle_pose.clear()
	for joint: Node3D in _joints:
		_idle_pose.append(joint.quaternion)


func _restore_idle() -> void:
	for i: int in range(_joints.size()):
		_joints[i].quaternion = _idle_pose[i]


## amount：0 是機庫全景，1 是左翼近景。
func _aim(amount: float) -> void:
	_camera.position = _home_position.lerp(_vector("camera_position"), amount)
	_camera.look_at(_home_target.lerp(_vector("camera_target"), amount))
	_camera.h_offset = lerpf(_home_offset, 0.0, amount)


func _ramp(key: String) -> float:
	var span: Array = _data[key]
	return smoothstep(float(span[0]), float(span[1]), time)


func _vector(key: String) -> Vector3:
	var values: Array = _data[key]
	return Vector3(float(values[0]), float(values[1]), float(values[2]))


func _build_effects() -> void:
	_weld_light = OmniLight3D.new()
	_weld_light.light_color = Color("b9dcff")
	_weld_light.omni_range = 9.0
	_weld_light.visible = false
	add_child(_weld_light)

	var glow_material: StandardMaterial3D = StandardMaterial3D.new()
	glow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_material.albedo_color = Color("eef7ff")
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 0.16
	ball.height = 0.32
	ball.material = glow_material
	_weld_glow = MeshInstance3D.new()
	_weld_glow.mesh = ball
	_weld_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_weld_glow.visible = false
	add_child(_weld_glow)

	var spark_material: StandardMaterial3D = StandardMaterial3D.new()
	spark_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_material.vertex_color_use_as_albedo = true
	var bit: BoxMesh = BoxMesh.new()
	bit.size = Vector3(0.05, 0.05, 0.05)
	bit.material = spark_material
	var fade: Gradient = Gradient.new()
	fade.set_color(0, Color("fff3c8"))
	fade.set_color(1, Color("c2410c"))
	var shrink: Curve = Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	_sparks = CPUParticles3D.new()
	_sparks.emitting = false
	_sparks.one_shot = true
	_sparks.amount = 48
	_sparks.lifetime = 0.8
	_sparks.explosiveness = 0.85
	_sparks.mesh = bit
	_sparks.direction = Vector3(-0.6, 1.0, 0.4)
	_sparks.spread = 55.0
	_sparks.initial_velocity_min = 2.5
	_sparks.initial_velocity_max = 6.5
	_sparks.gravity = Vector3(0.0, -9.8, 0.0)
	_sparks.color_ramp = fade
	_sparks.scale_amount_curve = shrink
	_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sparks)

	_work_light = SpotLight3D.new()
	_work_light.light_color = Color("ffe9c4")
	_work_light.spot_range = 14.0
	_work_light.spot_angle = 24.0
	_work_light.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_work_light.visible = false
	add_child(_work_light)

## 暫定：拆板後的接頭短暫閃光，獨立於裝回後的三次焊接。
func _setup_contact() -> void:
	var settings: Dictionary = _data["contact_glint"]
	var point: Array = settings["point"]
	_contact = OmniLight3D.new()
	_contact.position = _wing.point_at(point[0], point[1], point[2])
	_contact.light_color = Color("c2d4ff")
	_contact.omni_range = settings["range"]
	_contact.visible = false
	add_child(_contact)
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = settings["radius"]
	sphere.height = sphere.radius * 2.0
	sphere.material = (_weld_glow.mesh as SphereMesh).material
	_glint = MeshInstance3D.new()
	_glint.mesh = sphere
	_glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_contact.add_child(_glint)


func _update_contact() -> void:
	var settings: Dictionary = _data["contact_glint"]
	var strength: float = 0.0
	for peak: float in settings["flashes"]:
		strength = maxf(strength, 1.0 - smoothstep(0.0, float(settings["duration"]) * 0.5, absf(time - peak)))
	_contact.visible = strength > 0.0
	_contact.light_energy = strength * float(settings["energy"])
	_glint.scale = Vector3.ONE * maxf(strength, 0.01)
