extends Node3D
## 場 03《殘破的艦體》的簡短版演出（暫定）：鏡頭到左翼、三次焊光、工作燈掃過、回到全景。
## 掛載於 Node3D，由 hangar.gd 建立，不需要預先放好的子節點；燈光與火花由本腳本產生。
## 只負責畫面：修復結果在演出開始前就已存檔，跳過或中途關閉都不影響進度。
## 時間、位置與字幕來自 data/prologue.json 的 hull_repair。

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
var _arm_from: float = 0.0
var _arm_travel: float = 0.0
var _line_count: int = 0
var _weld_light: OmniLight3D
var _weld_glow: MeshInstance3D
var _sparks: CPUParticles3D
var _work_light: SpotLight3D


func setup(data: Dictionary, camera: Camera3D, anim: AnimationPlayer) -> void:
	_data = data
	_camera = camera
	_anim = anim
	_build_effects()


## home_*：機庫全景的鏡頭位置、注視點與水平偏移，演出結束時回到這裡。
func start(home_position: Vector3, home_target: Vector3, home_offset: float) -> void:
	_home_position = home_position
	_home_target = home_target
	_home_offset = home_offset
	time = 0.0
	weld_count = 0
	_line_count = 0
	# 機械臂從目前的動作加速走到工作位置，避免瞬間跳動。
	_arm_from = _anim.current_animation_position
	_arm_travel = fposmod(float(_data["arm_work_time"]) - _arm_from, _anim.current_animation_length)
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
		_sparks.restart()
	if time >= float(_data["seconds"]):
		_finish()
		return
	if time > float(_data["arm_leave"]):
		_anim.advance(delta)
	else:
		var reach: float = smoothstep(0.0, float(_data["arm_arrive"]), time)
		_anim.seek(fposmod(_arm_from + _arm_travel * reach, _anim.current_animation_length), true)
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
	_sparks.emitting = false
	_aim(0.0)
	finished.emit()


func _apply() -> void:
	_aim(_ramp("camera_in") * (1.0 - _ramp("camera_out")))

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
	_weld_light.position = _vector("weld_point") + Vector3(0.0, 0.5, 0.0)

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
	_weld_glow.position = _vector("weld_point")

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
	_sparks.position = _vector("weld_point")

	_work_light = SpotLight3D.new()
	_work_light.light_color = Color("ffe9c4")
	_work_light.spot_range = 14.0
	_work_light.spot_angle = 24.0
	_work_light.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_work_light.visible = false
	add_child(_work_light)
