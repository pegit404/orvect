extends Node
## 星艦整合測試。掛載於 Node，以場景方式執行：
## godot --headless --fixed-fps 60 --path game res://tests/test_flight.tscn

const TIMEOUT_SECONDS: float = 90.0
const ACTIONS: Array[String] = ["move_forward", "move_back", "move_left", "move_right",
	"move_up", "move_down", "roll_left", "roll_right", "boost", "free_look", "interact"]

var level: Node3D
var ship: Ship
var failures: int = 0


func _ready() -> void:
	get_tree().create_timer(TIMEOUT_SECONDS, true, false, true).timeout.connect(_on_timeout)
	_run()


func _run() -> void:
	level = (load("res://scenes/levels/flight_test.tscn") as PackedScene).instantiate() as Node3D
	# 移除隨機地形與物件，讓每項測試只面對自己建立的障礙。
	level.get_node("AsteroidField").free()
	level.get_node("Props").free()
	level.get_node("BasaltRuin").free()
	level.get_node("SurveyTruss").free()
	add_child(level)
	ship = level.get_node("Ship") as Ship
	await _frames(5)
	await _test_pause()
	await _test_directions()
	await _test_stop_and_diagonal()
	await _test_camera()
	await _test_assist()
	await _test_boost()
	await _test_thruster_vfx()
	await _test_collision()
	await _test_interaction()
	await _test_respawn()
	_test_fleet_style()
	print("PASS" if failures == 0 else "FAILED: %d" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func _pause_action() -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = "pause_flight"
	event.pressed = true
	get_viewport().push_input(event)
	event.pressed = false
	get_viewport().push_input(event)


func _test_pause() -> void:
	var menu: CanvasLayer = level.get_node("PauseMenu") as CanvasLayer
	var hud: CanvasLayer = level.get_node("FlightHud") as CanvasLayer
	var before: Transform3D = ship.global_transform
	_pause_action()
	_check(get_tree().paused and menu.visible and menu.can_process() and not ship.can_process(), "暫停時只操作選單")
	Input.action_press("move_forward")
	await _frames(3)
	Input.action_release("move_forward")
	_check(ship.global_transform == before, "暫停期間星艦不移動")
	(menu.get_node("%Options") as Button).pressed.emit()
	(menu.get_node("%SettingsPanel/ShowHud") as CheckButton).button_pressed = false
	_check(not hud.visible, "設定可隱藏飛行資訊")
	(menu.get_node("%SettingsPanel/ShowHud") as CheckButton).button_pressed = true
	_pause_action()
	_check(get_tree().paused and (menu.get_node("%Actions") as Control).visible, "設定返回時仍暫停")
	(menu.get_node("%Quit") as Button).pressed.emit()
	var dialog: ConfirmationDialog = menu.get_node("%Confirm") as ConfirmationDialog
	_check(dialog.visible and get_tree().paused, "離開遊戲前要求確認")
	dialog.hide()
	_pause_action()
	_check(not get_tree().paused and not menu.visible and ship.can_process(), "再次按下暫停鍵恢復飛行")
	_pause_action()
	(menu.get_node("%Resume") as Button).pressed.emit()
	_check(not get_tree().paused and not menu.visible, "繼續飛行按鈕解除暫停")


func _test_directions() -> void:
	var expected: Dictionary[String, Vector3] = {
		"move_forward": Vector3.FORWARD, "move_back": Vector3.BACK,
		"move_left": Vector3.LEFT, "move_right": Vector3.RIGHT,
		"move_up": Vector3.UP, "move_down": Vector3.DOWN,
	}
	for action: String in expected:
		await _reset()
		Input.action_press(action)
		await _frames(30)
		_check(ship.position.normalized().dot(expected[action]) > 0.999, action + " 方向")
	for key: Key in [KEY_CTRL, KEY_X]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.pressed = true
		_check(event.is_action("move_down"), "下降鍵 " + OS.get_keycode_string(key))
	await _reset()
	await _frames(60)
	_check(ship.position.length() < 0.001, "沒有輸入時不漂移")


func _test_stop_and_diagonal() -> void:
	await _reset()
	for action: String in ["move_forward", "move_right", "move_up"]:
		Input.action_press(action)
	await _frames(90)
	await _frames(60)
	_check(absf(ship.velocity.length() - ship.model.max_speed) < 0.1, "斜向速度等於上限")
	_release()
	await _frames(150)
	_check(ship.velocity.length() < 0.2, "輔助模式放開後停止")


func _test_camera() -> void:
	await _reset()
	_check(ship.camera_rig.camera.is_current(), "追蹤攝影機啟用")
	ship.steer(Vector2(-PI / 2.0 / ship.model.mouse_sensitivity, 0.0))
	await _frames(90)
	_check((-ship.global_basis.z).dot(Vector3.LEFT) > 0.999, "滑鼠左移時星艦左轉")
	Input.action_press("move_forward")
	await _frames(30)
	_check(ship.velocity.normalized().dot(Vector3.LEFT) > 0.99, "轉向後前進方向正確")
	_release()
	var heading: Vector3 = -ship.global_basis.z
	Input.action_press("free_look")
	ship.camera_rig.look_around(Vector2(500.0, 0.0))
	await _frames(20)
	_check((-ship.global_basis.z).dot(heading) > 0.9999, "環視時航向不變")
	_check((-ship.camera_rig.global_basis.z).dot(heading) < 0.6, "環視時相機轉動")
	_release()
	await _frames(90)
	_check((-ship.camera_rig.global_basis.z).dot(heading) > 0.999, "放開後相機歸位")
	var far_arm: float = float(ship.model.camera_views[1]["distance"])
	_press_key(KEY_V)
	await _frames(90)
	_check(absf(ship.camera_rig.arm.spring_length - far_arm) < 0.1, "V 切換遠視角")
	_press_key(KEY_V)
	await _reset()
	Input.action_press("roll_right")
	await _frames(30)
	_release()
	await _frames(60)
	_check(ship.global_basis.y.x > 0.5, "E 向右滾轉")


func _test_assist() -> void:
	await _reset()
	_press_key(KEY_B)
	_press_key(KEY_B)
	await _frames(2)
	_check(ship.assist_name() == "全手動", "B 切換到全手動")
	Input.action_press("move_forward")
	await _frames(60)
	_release()
	await _frames(2)
	var speed: float = ship.current_speed()
	await _frames(60)
	_check(speed > 10.0 and absf(ship.current_speed() - speed) < 0.1, "全手動保留慣性")
	_press_key(KEY_B)
	await _frames(2)
	_check(ship.assist_name() == "輔助", "B 循環回輔助")


func _press_key(key: Key) -> void:
	for down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.pressed = down
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func _test_boost() -> void:
	await _reset()
	Input.action_press("boost")
	await _frames(30)
	_check(ship.states.is_in(&"Cruise") and ship.energy.current == 100.0, "靜止按 Shift 不耗能")
	Input.action_press("move_forward")
	await _frames(90)
	_check(ship.states.is_in(&"Boost") and ship.velocity.length() > ship.model.max_speed + 5.0, "衝刺速度")
	await _frames(180)
	_check(ship.states.is_in(&"Cruise") and ship.energy.locked, "能量耗盡退出衝刺")
	await _frames(120)
	_check(ship.states.is_in(&"Cruise"), "未放開 Shift 不會重新衝刺")
	Input.action_release("boost")
	await _frames(60)
	_check(ship.energy.current > 30.0 and not ship.energy.locked, "能量回復")


func _test_thruster_vfx() -> void:
	await _reset()
	var fleet: Node3D = ship.fleet_visual
	var port: MeshInstance3D = (fleet.get("current") as Node3D).find_child("Exhaust_Port", true, false) as MeshInstance3D
	var starboard: MeshInstance3D = (fleet.get("current") as Node3D).find_child("Exhaust_Starboard", true, false) as MeshInstance3D
	_check(port != null and starboard != null, "左右主引擎尾焰存在")
	if port == null or starboard == null:
		return
	var material: ShaderMaterial = port.material_override as ShaderMaterial
	_check(material != null and starboard.material_override is ShaderMaterial, "左右尾焰套用動態材質")
	if material == null:
		return
	var idle: float = float(material.get_shader_parameter("extension"))
	var phase_start: float = float(material.get_shader_parameter("flow_phase"))
	Input.action_press("move_forward")
	await _frames(60)
	var normal_thrust: float = float(fleet.get("thrust_level"))
	var normal_energy: float = float(material.get_shader_parameter("intensity"))
	var normal_phase: float = float(material.get_shader_parameter("flow_phase"))
	var normal_length: float = float(material.get_shader_parameter("extension"))
	_check(normal_thrust > 0.4 and normal_thrust < 0.7 and normal_length > idle, "一般前進平滑延長尾焰")
	_check(float(material.get_shader_parameter("flow_phase")) > phase_start, "尾焰流動相位更新")
	Input.action_press("boost")
	await _frames(40)
	_check(float(fleet.get("thrust_level")) > normal_thrust and float(material.get_shader_parameter("extension")) > normal_length, "衝刺尾焰更長")
	_check(float(material.get_shader_parameter("intensity")) > normal_energy, "衝刺尾焰更亮")
	var boost_phase: float = float(material.get_shader_parameter("flow_phase"))
	_check((boost_phase - normal_phase) / 40.0 > (normal_phase - phase_start) / 60.0, "衝刺每幀流動相位增量更大")
	_release()
	await _frames(120)
	_check(float(fleet.get("thrust_level")) < 0.01, "放開推進後尾焰回到待機")
	Input.action_press("move_back")
	await _frames(40)
	_check(float(fleet.get("thrust_level")) < 0.01, "倒車不啟動後方主引擎")
	_release()
	ship.hull.take_damage(999.0)
	await _frames(5)
	_check(not port.visible and not starboard.visible, "艦體失效熄滅雙尾焰")
	await _reset()
	_check(port.visible and starboard.visible and float(fleet.get("thrust_level")) < 0.01, "重生重置尾焰")


func _test_collision() -> void:
	await _reset()
	var wall: StaticBody3D = StaticBody3D.new()
	var collider: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(60, 60, 0.5)
	collider.shape = box
	wall.add_child(collider)
	wall.position = Vector3(0, 0, -60)
	level.add_child(wall)
	Input.action_press("move_forward")
	Input.action_press("boost")
	await _frames(120)
	_check(ship.position.z > -60.0, "衝刺不穿牆")
	_check(ship.hull.current < 100.0 and ship.hull.current > 0.0, "撞擊扣耐久")
	_check(ship.velocity.length() < 2.0, "撞牆後速度歸零")
	var after_hit: float = ship.hull.current
	await _frames(60)
	_check(ship.hull.current == after_hit, "貼牆不持續扣耐久")
	wall.free()


func _tap_interact() -> void:
	Input.action_press("interact")
	await _frames(3)
	Input.action_release("interact")
	await _frames(5)


func _test_interaction() -> void:
	await _reset()
	var core: RigidBody3D = _spawn("res://scenes/props/salvage_core.tscn", Vector3(0, 0, -8))
	var crate: RigidBody3D = _spawn("res://scenes/props/cargo_crate.tscn", Vector3(4, 0, -9))
	await _frames(5)
	_check(ship.interactor.target == core, "吸附最靠近準星的物件")
	await _tap_interact()
	_check(ship.interactor.held == core and ship.interactor.collected == 0, "放開 F 保持核心綁定")
	await _tap_interact()
	_check(ship.interactor.collected == 1 and not is_instance_valid(core), "再次按 F 收納核心")
	_check(ship.interactor.target == crate, "吸附附近貨箱")
	var cross: Control = level.get_node("FlightHud/Root/Crosshair")
	var point: Vector2 = ship.camera_rig.camera.unproject_position(crate.global_position)
	_check((cross.global_position + cross.size * 0.5).distance_to(point) < 2.0, "準星對齊貨箱")
	Input.action_press("interact")
	await _frames(90)
	Input.action_release("interact")
	await _frames(5)
	_check(ship.interactor.held == crate, "長按不重複切換，鬆開仍綁定")
	_check(crate.global_position.distance_to(ship.interactor.hold_point.global_position) < 0.5, "物件移到抓取點")
	_check(ship.position.length() < 0.001, "抓取不推動星艦")
	ship.interactor.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	crate.global_position = Vector3(25, 0, -6)
	await _frames(5)
	_check(ship.interactor.held == crate and ship.interactor.target == crate, "失焦與超出範圍仍綁定")
	await _tap_interact()
	_check(ship.interactor.held == null and crate.linear_velocity.length() < 1.0, "再次按 F 放下不拋擲")
	crate.global_position = Vector3(9, 0, -5)
	await _frames(5)
	_check(ship.interactor.target == null, "準星遠離時不吸附")
	crate.global_position = Vector3(0, 0, -7)
	await _frames(5)
	await _tap_interact()
	_check(ship.interactor.held == crate, "可再次綁定")
	crate.free()
	await _frames(5)
	_check(ship.interactor.held == null, "抓取中物件被刪除")


func _test_respawn() -> void:
	await _reset()
	ship.position = Vector3(30, 0, 0)
	ship.hull.take_damage(999.0)
	Input.action_press("move_forward")
	await _frames(20)
	_check(ship.states.is_in(&"Disabled") and ship.velocity.length() < 0.2, "耐久歸零停止操作")
	_release()
	await _frames(90)
	_check(ship.is_operable() and ship.hull.current == 100.0 and ship.position.length() < 0.01, "重置星艦")


func _test_fleet_style() -> void:
	var fleet: Node3D = ship.get_node("Visual/ShipModel") as Node3D
	var model: Node3D = fleet.get("current") as Node3D
	_check(model.scene_file_path.ends_with("ember_folding.glb"), "餘燼號折疊模型")
	var deck: AnimationPlayer = model.get_node("AnimationPlayer") as AnimationPlayer
	_check(deck.has_animation(&"DeckFold") and not deck.is_playing() and is_zero_approx(deck.current_animation_position), "飛行時艦面維持收納")
	_check(model.has_node("03_Turret_Port") and model.has_node("03_Turret_Starboard"), "飛行時保留左右雙砲")
	var missing: int = 0
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var visual: MeshInstance3D = node as MeshInstance3D
		for surface: int in range(visual.mesh.get_surface_count()):
			if visual.get_surface_override_material(surface) == null:
				missing += 1
	_check(missing == 0, "餘燼號材質全數套用")


func _spawn(path: String, at: Vector3) -> RigidBody3D:
	var body: RigidBody3D = (load(path) as PackedScene).instantiate() as RigidBody3D
	body.position = at
	level.add_child(body)
	return body


func _reset() -> void:
	_release()
	ship.reset_ship()
	await _frames(2)


func _release() -> void:
	for action: String in ACTIONS:
		Input.action_release(action)


func _frames(count: int) -> void:
	for index: int in range(count):
		await get_tree().physics_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("ok   ", label)
	else:
		failures += 1
		print("FAIL ", label, "｜位置 ", ship.position, " 速度 ", ship.velocity)


func _on_timeout() -> void:
	print("FAIL 逾時")
	get_tree().quit(1)
