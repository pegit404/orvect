extends Node
## 星艦整合測試。掛載於 Node，無預設子節點。載入飛行場景的 BasaltRuin/Maze/GeneratedMaze 的 LaserGrid1、PatrolDrone、DroneWreck、Sentry、Airlock、ExitGate、EscapeAlarm、Vent、FlightHud/DroneTracker、FlightHud/Radar、BasaltRuin/Maze/LightTrail、FlightHud/EscapeStatus、Transmission/Subtitle、NavBeacons、Laser、Ship 的 CollisionShape3D、PortHull、StarboardHull、Ship/Visual/RollJets、Ship/Searchlight、Ship/HitFeedback、Ship/PlasmaFeedback、Props 與 AsteroidField。
## godot --headless --fixed-fps 60 --path game res://tests/test_flight.tscn

const LaserGrid := preload("res://scripts/levels/environment/laser_grid_trap.gd")
const LaserCycle := preload("res://scripts/core/laser_cycle.gd")
const StationLayout := preload("res://scripts/core/station_layout.gd")
## 包含分階段回正等待時間，以固定幀率的模擬秒數計算。
const TIMEOUT_SECONDS: float = 120.0
const ACTIONS: Array[String] = ["move_forward", "move_back", "move_left", "move_right",
	"move_up", "move_down", "roll_left", "roll_right", "boost", "free_look", "interact"]

var level: Node3D
var ship: Ship
var failures: int = 0
var _closed_strip_count: int = 0


func _ready() -> void:
	get_tree().create_timer(TIMEOUT_SECONDS, true, false, true).timeout.connect(_on_timeout)
	_run()


func _run() -> void:
	level = (load("res://scenes/levels/flight_test.tscn") as PackedScene).instantiate() as Node3D
	level.get_node("SurveyTruss").free()
	add_child(level)
	ship = level.get_node("Ship") as Ship
	_test_station()
	await _test_drift()
	await _test_laser_click()
	await _test_cannon()
	await _test_drone()
	await _test_radar()
	await _test_airlock()
	await _test_cores()
	_test_maze()
	_check(not level.has_node("BasaltRuin/Maze/GeneratedMaze/DroneWreck"), "殘骸到期自動清除")
	await _test_lasers()
	await _test_maze_wall()
	await _test_beacons()
	await _test_vent()
	await _test_sentry()
	await _test_level()
	# 環境驗證完成後清場，讓其餘測試只面對自己建立的障礙。
	level.get_node("AsteroidField").free()
	level.get_node("Props").free()
	level.get_node("BasaltRuin").free()
	await _frames(5)
	_check(not level.get_node("Laser").has_node("Scorch"), "冷卻後自動清除牆面焦痕")
	await _test_pause()
	_test_searchlight()
	_send_action("fire_laser")
	await _frames(3)
	_check(level.get_node("Laser").has_node("Pulse"), "沒有鎖定目標也能向太空開火")
	await _test_directions()
	await _test_stop_and_diagonal()
	await _test_camera()
	await _test_camera_motion()
	await _test_camera_level()
	await _test_assist()
	await _test_boost()
	await _test_thruster_vfx()
	await _test_hull_fit()
	await _test_collision()
	await _test_interaction()
	await _test_respawn()
	_test_fleet_style()
	level.free()
	# 固定幀率測試會快於音訊執行緒，等待播放器完成釋放。
	await _frames(2)
	OS.delay_msec(200)
	await _frames(2)
	print("PASS" if failures == 0 else "FAILED: %d" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func _test_level() -> void:
	await _reset()
	var maze: Node3D = level.get_node("BasaltRuin/Maze")
	ship.global_transform = maze.global_transform.translated_local(Vector3(0, 0, 60))
	ship.aim = ship.global_basis.get_rotation_quaternion()
	ship.camera_rig.snap()
	var view: Transform3D = ship.camera_rig.camera.global_transform
	Input.action_press("roll_right")
	await _frames(12)
	var active: int = 0
	for child: Node in ship.jets.get_children():
		if (child as CPUParticles3D).emitting:
			active += 1
	_check(active == 2, "翻滾時兩個對角翼尖噴嘴啟動")
	_release()
	var speed: float = ship.roll.speed
	var angle: float = ship.roll.angle
	await _frames(4)
	_check(ship.roll.angle > angle and ship.roll.speed < speed and ship.roll.speed > 0.0, "放鍵後慣性滑行並減速")
	_send_action("auto_level")
	await _frames(2)
	_check(ship.roll.leveling, "H 啟動水平校準")
	Input.action_press("roll_left")
	await _frames(3)
	_release()
	_check(not ship.roll.leveling and ship.roll.speed < 0.0, "手動翻滾中斷回正")
	_send_action("auto_level")
	await _frames(100)
	_check(not ship.roll.leveling and ship.global_basis.y.dot(maze.global_basis.y) > 0.9999, "迷宮內回正對齊傾斜站體")
	_check(ship.camera_rig.camera.global_transform.is_equal_approx(view), "回正時鏡頭固定")
	Input.action_press("roll_right")
	await _frames(30)
	_release()
	await _frames(95)
	var before: float = ship.roll.angle
	await _frames(12)
	_check(ship.roll.angle < before and ship.roll.angle > 0.0, "迷宮內放開翻滾後延遲回正")
	Input.action_press("roll_right")
	await _frames(5)
	_check(ship.roll.speed > 0.0, "手動翻滾接管緩慢回正")
	_release()
	await _frames(420)
	_check(ship.global_basis.y.dot(maze.global_basis.y) > 0.9999, "自動回正對齊站體水平")
	await _reset()


func _test_sentry() -> void:
	await _reset()
	var turret: StaticBody3D = level.get_node("BasaltRuin/Maze/GeneratedMaze/Sentry")
	var approach: Transform3D = turret.global_transform.translated_local(Vector3(0, -10, 12))
	ship.global_transform = turret.global_transform.translated_local(Vector3(18, -10, 0))
	ship.aim = ship.global_basis.get_rotation_quaternion()
	await _frames(100)
	_check(turret.state == turret.State.IDLE and ship.hull.current == 100.0, "砲塔無法穿牆鎖定")
	ship.global_transform = approach
	await _frames(15)
	_check(turret.state == turret.State.WARNING and ship.hull.current == 100.0, "砲塔開火前預警")
	get_tree().paused = true
	await _frames(95)
	get_tree().paused = false
	_check(turret.state == turret.State.WARNING and ship.hull.current == 100.0, "暫停凍結砲塔")
	ship.global_transform = approach.translated_local(Vector3(6, 0, 0))
	await _frames(80)
	_check(turret.state == turret.State.COOLDOWN and ship.hull.current == 100.0, "側移閃避固定射線")
	await _frames(180)
	_check(ship.hull.current == 85.0, "砲塔命中一次扣除耐久")
	ship.look_at(turret.global_position, turret.global_basis.y)
	ship.aim = ship.global_basis.get_rotation_quaternion()
	for hit: int in 3:
		_send_action("fire_laser")
		await _frames(5)
	_check(turret.state == turret.State.DISABLED and turret.armor == 0, "左鍵三次癱瘓砲塔")
	await _frames(190)
	_check(ship.hull.current == 85.0, "砲塔停機後不再造成傷害")
	await _reset()


func _test_cannon() -> void:
	var laser: Node3D = level.get_node("Laser")
	laser._charge.active = true
	for tick: int in 90:
		laser._charge.advance(1.0 / 60.0)
	_check(laser._charge.release() == 1.0, "恰好蓄力九十幀可達滿額")
	var event: InputEventAction = InputEventAction.new()
	event.action = &"charge_cannon"
	_send_action(event.action)
	await _frames(2)
	_check(not laser.has_node("ChargedPulse"), "短按取消蓄力")
	event.pressed = true
	get_viewport().push_input(event)
	await _frames(25)
	_check(laser.crosshair.charge > 0.0 and laser.crosshair.charge < 1.0, "主砲蓄力進度")
	get_tree().paused = true
	get_tree().paused = false
	_check(laser.crosshair.charge == 0.0, "暫停清除蓄力")
	get_viewport().push_input(event)
	await _frames(100)
	_check(laser.crosshair.charge == 1.0 and not laser.has_node("ChargedPulse"), "蓄滿等待放開")
	_check(laser._charge.damage(0.0) == 1 and laser._charge.damage(0.5) == 2 and laser._charge.damage(1.0) == 3, "蓄力傷害分級")
	event.pressed = false
	get_viewport().push_input(event)
	await _frames(2)
	var shot: Node3D = laser.get_node_or_null("ChargedPulse")
	_check(shot != null and shot.get_child_count() == 1 and laser.crosshair.charge == 0.0, "放開只發射一道主砲")
	if shot != null and shot.get_child_count() == 1:
		var beam: MeshInstance3D = shot.get_child(0)
		var start: Vector3 = beam.global_position - beam.global_basis.y * beam.mesh.size.y * 0.5
		_check(start.distance_to(laser.cannon.muzzle.global_position) < 0.01 and is_equal_approx(beam.mesh.size.x, laser.settings.cannon.max_width), "滿蓄光束從中央砲口射出")
	var hud: FlightHud = level.get_node("FlightHud")
	var normal_width: float = hud.heat_bar.size.x
	_check(hud.heat_bar.value == 50.0, "滿蓄主砲增加一半過熱度")
	for i: int in 3:
		_send_action("fire_laser")
		await _frames(8)
	_check(hud.heat_bar.value == 87.5, "雙砲與主砲共用熱量且連射不降溫")
	laser.set_charging(true)
	await _frames(45)
	_check(laser.heat.percent == 87.5, "蓄力期間不降溫")
	_send_action("fire_laser")
	await _frames(3)
	var full_ring: float = hud.crosshair.cooldown
	_check(full_ring > 0.0 and full_ring <= 1.0, "過熱顯示準星冷卻環")
	var config: Dictionary = laser.settings.heat
	var duration: float = float(config.delay_seconds) + (laser.heat.percent - float(config.unlock_at)) / float(config.per_second)
	var rounded: float = ceilf(duration * 10.0) / 10.0
	_check(hud.heat_value.text.contains("%.1f 秒" % rounded), "過熱倒數包含散熱前等待時間")
	_check(hud.heat_bar.size.x == normal_width, "滿熱倒數不撐寬星艦面板")
	_check(laser.heat.locked and not laser._charge.active and hud.heat_value.text.contains("過熱鎖定"), "過熱鎖定並取消蓄力")
	laser.set_charging(false)
	laser.set_charging(true)
	_send_action("fire_laser")
	_check(not laser._charge.active and laser._pending == 0 and laser._power == 0.0, "過熱禁止雙砲和主砲")
	await _frames(60)
	var left: float = laser.heat.percent
	var ring: float = hud.crosshair.cooldown
	_check(ring > 0.0 and ring < full_ring, "冷卻環隨剩餘時間縮短")
	var remaining: float = laser.heat.seconds_until_unlock()
	var display: String = hud.heat_value.text
	_check(display.contains("秒") and is_equal_approx(remaining, (left - float(laser.settings.heat.unlock_at)) / float(laser.settings.heat.per_second)), "散熱倒數至解鎖門檻")
	_check(left < 100.0 and laser.heat.locked, "停火後散熱，仍維持鎖定")
	get_tree().paused = true
	await _frames(5)
	get_tree().paused = false
	_check(laser.heat.seconds_until_unlock() == remaining and hud.heat_value.text == display, "暫停凍結解鎖倒數")
	_check(laser.heat.percent == left, "暫停凍結散熱")
	_check(hud.crosshair.cooldown == ring, "暫停凍結冷卻環")
	await _frames(ceili(remaining * Engine.physics_ticks_per_second) + 2)
	_check(hud.crosshair.cooldown == 0.0 and hud.crosshair.flash_left > 0.0, "解鎖時準星閃青光")
	await _frames(ceili(float(config.unlock_flash_seconds) * Engine.physics_ticks_per_second) + 2)
	_check(hud.crosshair.flash_left == 0.0, "準星恢復正常")
	_check(laser.heat.seconds_until_unlock() == 0.0 and not hud.heat_value.text.contains("秒"), "解鎖清除倒數")
	_check(not laser.heat.locked and laser.heat.percent <= laser.settings.heat.unlock_at and not laser.has_node("Pulse"), "散熱解鎖不自動補射")
	laser.set_charging(true)
	_check(laser._charge.active, "解鎖後能再次蓄力")
	laser.set_charging(false)
	_check(not laser.has_node("ChargedPulse"), "主砲光束消退")


func _test_laser_click() -> void:
	var laser: Node3D = level.get_node("Laser")
	var maze: Node3D = level.get_node("BasaltRuin/Maze")
	var button: InputEventMouseButton = InputMap.action_get_events(&"fire_laser")[0] as InputEventMouseButton
	_check(button != null, "雷射綁定滑鼠動作")
	ship.global_transform = maze.global_transform.translated_local(Vector3(0, 0, 60))
	ship.rotate_object_local(Vector3.UP, PI * 0.5)
	ship.aim = ship.global_basis.get_rotation_quaternion()
	ship.camera_rig.snap()
	await _frames(4)
	var sound: AudioStreamPlayer3D = ship.get_node("PlasmaFeedback")
	var camera: Camera3D = ship.camera_rig.camera
	var rest: Vector3 = ship.visual.position
	var origin: Vector3 = ship.global_position
	_send_action("fire_laser")
	await _frames(2)
	_check(sound.position == Vector3.ZERO and sound.playing and sound.stream.get_length() > 0, "雙砲齊射從艦體中央播放電漿音效")
	_check(ship.visual.position.z > rest.z and ship.global_position.is_equal_approx(origin) and ship.velocity.is_zero_approx(), "後座只移動外觀，艦體碰撞位置與速度保持不變")
	_check(not is_zero_approx(camera.v_offset) and not ship.get_node("HitFeedback").is_processing(), "開火震動不觸發受擊警報")
	_check(laser._muzzles.size() == 2 and laser._muzzles[0].light_energy > 0 and laser._muzzles[1].light_energy > 0, "雙砲口同步閃光")
	var sparks: CPUParticles3D = laser.get_node_or_null("ImpactSparks")
	_check(sparks != null and sparks.one_shot and sparks.gravity.is_zero_approx(), "命中產生單次無重力火花")
	await _frames(1)
	var pair: Node3D = laser.get_node_or_null("Pulse")
	var mark: Node3D = laser.get_node_or_null("Scorch")
	_check(pair != null and pair.get_child_count() == 2 and mark != null, "左鍵產生雙束雷射與牆面焦痕")
	if pair != null and mark != null:
		for i: int in 2:
			var mount: OmniLight3D = laser._muzzles[i]
			var barrel: MeshInstance3D = mount.get_parent() as MeshInstance3D
			var bolt: MeshInstance3D = pair.get_child(i) as MeshInstance3D
			var half: Vector3 = bolt.global_basis.y * (bolt.mesh as QuadMesh).size.y * 0.5
			var tip: Vector3 = barrel.to_global(Vector3(0, 0, barrel.get_aabb().position.z))
			_check(barrel.name.ends_with("_Barrel") and tip.distance_to(mount.global_position) < 0.001, "閃光位於實體砲管前端")
			_check((bolt.global_position - half).distance_to(tip) < 0.01, "光束從左右砲口射出")
			_check(-barrel.global_basis.z.normalized().dot(half.normalized()) > 0.9999, "光束與砲管同軸")
		var beam: Node3D = pair.get_child(0)
		_check(beam.mesh is QuadMesh and beam.mesh.material is ShaderMaterial, "白芯光束使用動態材質")
		if mark is Decal:
			_check(mark.texture_emission != null and mark.texture_albedo != null and mark.emission_energy > 0, "貼花包含熔融與焦黑紋理")
		var kick: Vector3 = ship.visual.position
		var vibration: Vector2 = Vector2(camera.h_offset, camera.v_offset)
		get_tree().paused = true
		await _frames(4)
		_check(sound.stream_paused and ship.visual.position == kick and Vector2(camera.h_offset, camera.v_offset) == vibration, "暫停凍結電漿音效、後座與震動")
		get_tree().paused = false
		var at: Vector3 = beam.global_position
		var impact: Vector3 = mark.global_position
		ship.global_position += maze.global_basis.y * 3.0
		await _frames(5)
		_check(laser._muzzles[0].light_energy == 0 and laser._muzzles[1].light_energy == 0, "砲口閃光自動熄滅")
		_check(beam.global_position.is_equal_approx(at) and mark.global_position.is_equal_approx(impact), "移動後雷射與焦痕仍在原地")
		await _frames(60)
		_check(ship.visual.position == rest and is_zero_approx(camera.h_offset) and is_zero_approx(camera.v_offset), "後座與射擊震動完全復位")
		_check(not is_instance_valid(pair) and is_instance_valid(mark), "雷射餘光消退後保留焦痕")
		if mark is Decal:
			_check(mark.emission_energy > 0 and mark.emission_energy < 8.0, "餘燼逐漸冷卻")
		_check(not is_instance_valid(sparks), "火花結束後釋放")
		var aim: Vector3 = ship.to_global(Vector3(5, 4, -12))
		for barrel: MeshInstance3D in laser._barrels:
			laser._track(barrel, aim)
			var axis: Vector3 = -barrel.global_basis.z.normalized()
			_check(axis.dot(barrel.global_position.direction_to(aim)) > 0.9999, "兩側砲塔可獨立水平與俯仰瞄準")
	_send_action("fire_laser")
	await _frames(2)
	await _reset()
	_check(not sound.playing and ship.visual.position == rest and is_zero_approx(camera.v_offset), "重生清除電漿音效與後座")
	level.get_node("FlightHud/Radar").visited.clear()


func _test_drone() -> void:
	var maze: Node3D = level.get_node("BasaltRuin/Maze")
	var drone: StaticBody3D = maze.get_node("GeneratedMaze/PatrolDrone")
	var start: Vector3 = drone.start
	var initial: Vector3 = drone.position
	await _frames(5)
	_check(drone.position != initial, "無人機沿通道巡邏")
	drone.position = start
	ship.global_transform = maze.global_transform.translated_local(start + Vector3.BACK * 22.0)
	ship.aim = ship.global_basis.get_rotation_quaternion()
	await _frames(4)
	var warning: Label = level.get_node("Transmission/Subtitle")
	var tracker: Control = level.get_node("FlightHud/DroneTracker")
	_check(not tracker.detected and not tracker.visible, "關閉氣閘遮蔽敵機雷達與鎖定框")
	_check(not warning.visible, "氣閘遮蔽時不播報敵機警告")
	_check(not drone._has_target(), "無人機無法隔著氣閘偵查")
	ship.global_transform = maze.global_transform.translated_local(start + Vector3.RIGHT * 26.0)
	ship.aim = ship.global_basis.get_rotation_quaternion()
	await _frames(20)
	_check(drone._display.visible and drone.position.x > start.x + 2.0, "無人機發現飛船並追擊")
	_check(tracker.detected and not tracker.locked and tracker.armor == drone.armor, "未瞄準時仍偵測無人機")
	_check(absf(tracker.distance - ship.global_position.distance_to(drone.global_position)) < 0.2, "敵機距離使用星艦位置")
	_check(warning.visible and warning.text.contains("敵方無人機"), "敵機接近顯示繁中警告")
	var left: float = level._subtitle_left
	await _frames(45)
	_check(level._subtitle_left < left, "追擊期間不重播警告")
	_check(drone.state == drone.State.WARNING, "無人機鎖定預警")
	var before: float = ship.hull.current
	await _frames(94)
	_check(ship.hull.current == before - float(drone.settings.damage), "無人機雷射命中扣除耐久")
	ship.look_at(drone.global_position, maze.global_basis.y)
	ship.aim = ship.global_basis.get_rotation_quaternion()
	ship.camera_rig.snap()
	await _frames(32)
	_check(drone.armor == int(drone.settings.armor), "只瞄準無人機不會自動射擊")
	var press: InputEventAction = InputEventAction.new()
	press.action = &"fire_laser"
	press.pressed = true
	get_viewport().push_input(press)
	await _frames(30)
	press.pressed = false
	get_viewport().push_input(press)
	_check(tracker.locked and tracker.visible and tracker.armor == int(drone.settings.armor) - 1, "按住左鍵只射一次並扣除一格耐久")
	_send_action("fire_laser")
	await _frames(4)
	_send_action("fire_laser")
	await _frames(16)
	_check(not tracker.detected and not tracker.visible and not tracker.locked, "擊毀後移除敵機標記")
	_check(drone.state == drone.State.DISABLED and drone._drop.visible, "瞄準擊毀無人機後掉落護盾")
	var wreck: Node3D = maze.get_node("GeneratedMaze/DroneWreck")
	_check(not warning.visible and wreck._parts.size() > 4, "擊毀後停止警告並分離機翼與裝甲")
	var wing: Node3D = wreck._parts[0]
	var pose: Transform3D = wing.transform
	get_tree().paused = true
	await _frames(5)
	get_tree().paused = false
	_check(wing.transform == pose, "暫停時殘骸凍結")
	var capacity: float = drone.settings.shield
	ship.global_position = drone.global_position
	await _frames(4)
	_check(wing.position != pose.origin and wing.basis != pose.basis, "拾取護盾後殘骸獨立漂浮翻滾")
	_check(not is_instance_valid(drone) and ship.hull.shield == capacity, "靠近回收無人機護盾且只能取得一次")
	before = ship.hull.current
	ship.hull.take_damage(5.0)
	_check(ship.hull.current == before and ship.hull.shield == capacity - 5.0, "護盾優先吸收傷害")
	ship.hull.take_damage(capacity)
	_check(ship.hull.current == before - 5.0 and ship.hull.shield == 0.0, "護盾耗盡只扣除溢出傷害")
	await _reset()
	level.get_node("FlightHud/Radar").visited.clear()


func _test_radar() -> void:
	var radar: Control = level.get_node("FlightHud/Radar")
	var maze: Node3D = level.get_node("BasaltRuin/Maze")
	var layout: StationLayout = maze.get("layout")
	_check(not radar.visible, "迷宮外收起雷達")
	var middle: Vector3i = Vector3i(2, 1, 2)
	ship.global_position = maze.to_global(layout.center(middle))
	await _frames(3)
	var trail: MultiMeshInstance3D = maze.get_node("LightTrail")
	_check(trail.visible and radar._guide.back() == layout.core_cells[0], "進入迷宮即引導第一枚核心")
	_check(radar.visible and radar.cell == middle and radar.nearby.size() == 27, "雷達正確換算傾斜站體的 27 格")
	var nav: Node3D = level.get_node("NavBeacons")
	var marker: Node3D = nav.MARKER.instantiate()
	nav.add_child(marker)
	nav.markers.append(marker)
	var number: Label3D = marker.get_node("Number")
	number.text = "01"
	marker.global_position = maze.to_global(layout.center(middle + Vector3i.RIGHT))
	number.hide()
	_check(radar._beacon_points().is_empty(), "雷達等待信標抵達")
	number.show()
	var stops: Array[Vector3i] = [middle + Vector3i.LEFT, middle, middle]
	# 獨立測試地圖加一條繞道，不改動實際迷宮。
	var sample: StationLayout = StationLayout.new()
	var gate: int = int(StationLayout.CONFIG.data.airlock.route_index)
	var front: Vector3i = sample.route[gate]
	var back: Vector3i = sample.route[gate + 1]
	var destination: Array[Vector3i] = [front]
	_check(sample.return_path(back, destination, 0, false) == [back, front], "返航無繞道時保留氣閘方向")
	sample._connect_cells(back, back + Vector3i.RIGHT)
	sample._connect_cells(back + Vector3i.RIGHT, front + Vector3i.RIGHT)
	sample._connect_cells(front + Vector3i.RIGHT, front)
	var detour: Array[Vector3i] = sample.return_path(back, destination, 0, false)
	_check(detour.size() > 2 and detour.back() == front and detour[1] != front, "返航優先繞過關閉氣閘")
	_check(sample.return_path(back, destination, 0, true) == [back, front], "氣閘開啟後返航恢復最短路線")
	_check(layout.return_index(middle, stops, 2) == 0 and layout.return_index(middle, stops, -1) == -1, "返航逆序略過同格信標")
	_check(layout.return_path(middle, stops, -1, false).back() == layout.route.front(), "返航最後指向入口")
	_send_action("beacon_return")
	await _frames(3)
	var announcement: Label = level.get_node("Transmission/Subtitle")
	if FileAccess.file_exists("user://ai_zira/return_start.wav") and Preferences.voice and Preferences.volume > 0:
		_check(level._speaker.playing, "返航播報載入本機語音")
	_check(announcement.visible and announcement.text.contains("沿信標路線返航"), "啟動返航播報")
	_check(radar._returning and radar._guide.back() == middle + Vector3i.RIGHT, "返航沿通道指向最新信標")
	_check(trail.material_override.get_shader_parameter("tint") == Color("38ff99"), "返航光流轉綠")
	_send_action("beacon_return")
	await _frames(3)
	_check(not announcement.visible, "取消返航停止播報")
	_check(not radar._returning and radar._guide.back() == layout.core_cells[0], "取消返航恢復核心導航")
	var points: Dictionary[String, Vector2] = radar._beacon_points()
	_check(points.has("01") and points["01"].is_equal_approx(radar._point(middle + Vector3i.RIGHT)), "雷達信標編號與傾斜迷宮座標一致")
	marker.global_position = maze.to_global(layout.center(middle + Vector3i.RIGHT * 2))
	_check(radar._beacon_points().is_empty(), "雷達隱藏範圍外信標")
	marker.global_position = maze.to_global(layout.center(middle))
	_send_action("beacon_recall")
	await _frames(3)
	_check(nav.markers.is_empty() and radar._beacon_points().is_empty(), "回收後雷達移除信標")
	ship.global_position = maze.to_global(layout.center(middle + Vector3i.UP))
	await _frames(3)
	_check(radar.cell.y == 2 and radar.nearby.size() == 18 and radar.visited.size() == 2, "雷達跨樓層並排除迷宮外格子")
	await _reset()
	_check(not trail.visible, "離開迷宮收起光流")
	_check(not radar.visible and radar.visited.has(middle), "重生保留本趟探索記錄")
	ship.global_position = maze.to_global(layout.center(layout.route[4]))
	await _frames(3)
	_check(trail.visible and radar._guide[1] == layout.route[3], "關閉氣閘前仍顯示接近方向")
	_closed_strip_count = trail.multimesh.instance_count
	var walls: int = 0
	for normal: Vector3i in StationLayout.DIRECTIONS:
		if normal.z == 0 and not layout.paths[layout.route[4]].has(layout.route[4] + normal):
			walls += 1
	_check(_closed_strip_count == walls, "光流只照亮關閉氣閘前的牆面")
	await _reset()
	_check(not radar.connected(layout.route[3], layout.route[4]), "雷達標示未開啟的氣閘")
	_check(not radar.connected(layout.vent_entry, layout.vent_exit), "雷達不提前揭露捷徑")
	ship.global_position = maze.to_global(layout.center(layout.route[4]))
	await _frames(3)
	var entry_marker: Node3D = nav.MARKER.instantiate()
	nav.add_child(entry_marker)
	nav.markers.append(entry_marker)
	entry_marker.global_position = maze.to_global(layout.center(layout.route.front()))
	entry_marker.get_node("Number").show()
	var was_enabled: bool = Preferences.voice
	Preferences.voice = false
	_send_action("beacon_return")
	await _frames(3)
	_check(announcement.visible and announcement.text.contains("射擊接點") and not level._speaker.playing, "靜音保留返航氣閘提示")
	var time_left: float = level._subtitle_left
	await _frames(4)
	_check(level._subtitle_left < time_left, "停在門前不重播返航提示")
	ship.global_position = entry_marker.global_position
	await _frames(3)
	_check(announcement.visible and announcement.text.contains("已抵達迷宮入口"), "抵達入口播報")
	Preferences.voice = was_enabled
	_send_action("beacon_recall")
	await _frames(3)


func _test_airlock() -> void:
	await _reset()
	var door: StaticBody3D = level.get_node("BasaltRuin/Maze/GeneratedMaze/Airlock")
	var front: Transform3D = door.global_transform.translated_local(Vector3(0, 0, 15))
	var through: Vector3 = -door.global_basis.z * 30.0
	ship.global_transform = front
	ship.aim = ship.global_basis.get_rotation_quaternion()
	await _frames(44)
	_check(ship.test_move(front, through), "氣閘未瞄準接點時封閉")
	ship.look_at(door.to_global(door._switch(1.0)), door.global_basis.y)
	ship.aim = ship.global_basis.get_rotation_quaternion()
	await _frames(40)
	_check(door.state == door.State.LOCKED, "瞄準氣閘但未開火仍封閉")
	_send_action("fire_laser")
	await _frames(4)
	_check(door.state == door.State.OPENING, "左鍵擊中接點開門")
	var panel: Node3D = door.get_node("DoorPanel0")
	var position_before: Vector3 = panel.position
	get_tree().paused = true
	await _frames(10)
	get_tree().paused = false
	_check(panel.position == position_before, "氣閘門扇隨暫停停止")
	await _frames(100)
	var route: Array[Vector3i] = level.get_node("BasaltRuin/Maze").layout.route
	var maze: Node3D = level.get_node("BasaltRuin/Maze")
	ship.global_position = maze.to_global(maze.layout.center(route[4]))
	await _frames(3)
	var strips: MultiMesh = maze.get_node("LightTrail").multimesh
	# 無畫面測試不從顯示卡讀回各燈條的變換，直接比對同一格開門前後的數量。
	_check(strips.instance_count > _closed_strip_count, "開門後光流延伸至氣閘另一側")
	_check(level.get_node("FlightHud/Radar").connected(route[3], route[4]), "雷達同步氣閘開啟")
	_check(door.state == door.State.OPEN and not ship.test_move(front, through), "氣閘開啟後可通過")
	await _reset()
	_check(not ship.test_move(front.translated(through), -through), "氣閘重生後仍能反向通行")


func _test_vent() -> void:
	await _reset()
	var maze: Node3D = level.get_node("BasaltRuin/Maze")
	var layout: StationLayout = maze.get("layout")
	var vent: StaticBody3D = maze.get_node("GeneratedMaze/Vent")
	var start: Vector3 = maze.to_global(layout.center(layout.vent_entry))
	var end: Vector3 = maze.to_global(layout.center(layout.vent_exit))
	ship.global_transform = Transform3D(maze.global_basis, start)
	ship.aim = ship.global_basis.get_rotation_quaternion()
	await _frames(45)
	_check(ship.test_move(ship.global_transform, end - start) and vent.get("remaining") == 3, "未瞄準時通風口保持封閉")
	ship.global_basis = vent.global_basis
	ship.aim = ship.global_basis.get_rotation_quaternion()
	await _frames(40)
	_check(vent.remaining == 3, "通風口等待左鍵開火")
	_send_action("fire_laser")
	await _frames(3)
	_check(vent.get("remaining") == 2, "左鍵射擊通風口一次")
	get_tree().paused = true
	_send_action("fire_laser")
	await _frames(42)
	get_tree().paused = false
	await _frames(3)
	_check(vent.get("remaining") == 2, "暫停凍結通風口射擊")
	for hit: int in 2:
		_send_action("fire_laser")
		await _frames(5)
	_check(level.get_node("FlightHud/Radar").connected(layout.vent_entry, layout.vent_exit), "雷達同步已打通的捷徑")
	_check(vent.get("remaining") == 0 and layout.paths[layout.vent_entry].has(layout.vent_exit)
		and layout.paths[layout.vent_exit].has(layout.vent_entry), "通風口破壞更新雙向路線")
	_check(not ship.test_move(ship.global_transform, end - start), "折疊餘燼號可穿越捷徑")
	await _reset()


func _test_beacons() -> void:
	var nav: Node3D = level.get_node("NavBeacons")
	var rows: VBoxContainer = level.get_node("FlightHud/Root/Status/Rows")
	_check(nav.info.get_parent() == rows and nav.info.text.contains("信標"), "信標資訊顯示在左上功能列表")
	var ruin: Node3D = level.get_node("BasaltRuin")
	await _reset()
	_send_action("beacon_deploy")
	await _frames(3)
	_check(nav.get_child_count() == 0, "未瞄準迷宮不消耗信標")
	var capacity: int = nav.get("capacity")
	for i: int in range(capacity + 1):
		ship.global_transform = ruin.global_transform.translated_local(Vector3(-9 + i * 3, 0, 34))
		ship.aim = ship.global_basis.get_rotation_quaternion()
		ship.camera_rig.snap()
		await _frames(4)
		_send_action("beacon_deploy")
		await _frames(3)
		if i == 0:
			_send_action("beacon_deploy")
			await _frames(3)
			_check(nav.get_child_count() == 1, "同一處不重複投射信標")
	_check(nav.get_child_count() == capacity, "信標數量不超過上限")
	if nav.get_child_count() == capacity:
		var first: Node3D = nav.get_child(0)
		var point: Vector3 = first.global_position
		_check(first.get_node("Number").visible and not first.get_node("Flare").visible, "信標抵達後展開編號")
		await _reset()
		_check(first.global_position.is_equal_approx(point), "重生保留信標位置")
		_send_action("beacon_recall")
		await _frames(3)
		_check(nav.get_child_count() == capacity - 1 and nav.get_child(0) == first, "優先回收最後投射的信標")
	for i: int in range(capacity):
		_send_action("beacon_recall")
		await _frames(2)
	_check(nav.get_child_count() == 0, "回收全部信標後可安全重按")


func _test_maze_wall() -> void:
	var ruin: Node3D = level.get_node("BasaltRuin")
	for speed: float in [7.0, 18.0]:
		await _reset()
		# 第一個轉彎處正前方的裝甲，艦首距牆約五公分。
		ship.global_transform = ruin.global_transform.translated_local(Vector3(0, 0, 18.70))
		ship.aim = ship.global_basis.get_rotation_quaternion()
		var incoming: Vector3 = -ship.global_basis.z * speed
		ship.velocity = incoming
		_check(ship.move_and_slide(), "命中迷宮牆面")
		ship._handle_collisions(incoming)
		_check(ship.get_node("HitFeedback").is_processing() == (speed > 8.0), "高速撞擊觸發受擊特效，安全擦碰不觸發")
		var expected: float = 100.0 if speed < 8.0 else 85.0
		_check(is_equal_approx(ship.hull.current, expected), "迷宮牆面依垂直速度扣血")
	await _reset()


func _test_lasers() -> void:
	var grid: LaserGrid = level.get_node("BasaltRuin/Maze/GeneratedMaze/LaserGrid1")
	var parent: Node = grid.get_parent()
	var beam: MeshInstance3D = grid.get_node("LaserBeams").get_child(0)
	var zone: CollisionShape3D = grid.get_node("DamageZone").get_child(0)
	_check(is_equal_approx((beam.mesh as CylinderMesh).top_radius, 0.5) and is_equal_approx((zone.shape as BoxShape3D).size.z, 1.0), "雷射加粗後維持原傷害區深度")
	_check(parent.has_node("LaserGrid2") and parent.has_node("LaserGrid3"), "三道雷射電網")
	var cycle: LaserCycle = LaserCycle.new()
	cycle.advance(2.5)
	_check(cycle.phase == LaserCycle.Phase.SAFE, "雷射關閉")
	cycle.advance(1.7)
	_check(cycle.phase == LaserCycle.Phase.WARNING, "雷射預警")
	cycle.advance(0.8)
	_check(cycle.phase == LaserCycle.Phase.ACTIVE, "雷射重啟")
	await _reset()
	grid.cycle = LaserCycle.new(3.0)
	ship.global_transform = grid.global_transform
	ship.aim = ship.global_basis.get_rotation_quaternion()
	await _frames(5)
	_check(ship.hull.current == 100.0 and not grid.get_node("LaserBeams").visible, "電網關閉時不扣血")
	grid.cycle = LaserCycle.new(4.5)
	await _frames(5)
	_check(ship.hull.current == 100.0 and grid.get_node("LaserBeams").visible, "預警無傷害")
	get_tree().paused = true
	var time: float = grid.cycle.elapsed
	await _frames(4)
	get_tree().paused = false
	_check(time == grid.cycle.elapsed, "暫停凍結電網")
	var fx: Node3D = ship.get_node("HitFeedback")
	var sparks: CPUParticles3D = fx.get_node("Sparks")
	var alert: ColorRect = fx.get_node("Alert/Edges")
	var camera: Camera3D = ship.camera_rig.camera
	_check(not alert.visible and not sparks.visible, "電網預警不觸發受擊警報")
	await _frames(30)
	_check(ship.hull.current == 75.0, "停在電網內啟動時受傷")
	_check(alert.visible and sparks.visible and not is_zero_approx(camera.h_offset), "受擊震動、警報和裝甲火花同步啟動")
	var offset: float = camera.h_offset
	get_tree().paused = true
	await _frames(5)
	get_tree().paused = false
	_check(camera.h_offset == offset, "暫停時凍結鏡頭震動")
	await _frames(35)
	_check(is_zero_approx(camera.h_offset) and is_zero_approx(camera.v_offset), "震動結束後鏡頭復位")
	_check(ship.hull.current == 75.0, "電網傷害冷卻")
	await _frames(13)
	_check(ship.hull.current == 50.0, "持續停留再次扣血")
	_check(alert.visible and sparks.visible, "再次受擊可重播")
	await _reset()
	_check(not alert.visible and not sparks.visible and is_zero_approx(camera.h_offset), "重置清除受擊特效")


func _test_cores() -> void:
	var maze: Node3D = level.get_node("BasaltRuin/Maze")
	var layout: StationLayout = maze.get("layout")
	var gate: StaticBody3D = maze.get_node("GeneratedMaze/ExitGate")
	var start: Transform3D = maze.global_transform.translated_local(layout.center(layout.route[-1]))
	var through: Vector3 = -maze.global_basis.z * layout.cell_size
	_check(layout.core_cells.size() == 3 and ship.test_move(start, through), "三枚核心尚未收集，撤離門封閉")
	_check(not layout.collect_core(layout.route[0], layout.center(layout.route[0])), "普通通道不計入核心")
	var reverse: StationLayout = StationLayout.new()
	var last: Vector3i = reverse.core_cells[-1]
	var targets: Array[Vector3i] = []
	reverse.next_core_located.connect(func(target: Vector3i) -> void: targets.append(target))
	reverse.collect_core(last, reverse.center(last))
	reverse.collect_core(last, reverse.center(last))
	_check(targets == [reverse.core_cells[0]], "逆序回收只播報一次正確樓層")
	_check(reverse.next_core_path(last).back() == reverse.core_cells[0], "逆序收集時導向第一枚未回收核心")
	var radar: Control = level.get_node("FlightHud/Radar")
	for i: int in layout.core_cells.size():
		var cell: Vector3i = layout.core_cells[i]
		_check(layout.paths[cell].size() == 1 and not layout.collect_core(cell, layout.center(layout.route[-1])), "核心位於死路，遠處無法收集")
		ship.global_transform = maze.global_transform.translated_local(layout.center(cell))
		ship.aim = ship.global_basis.get_rotation_quaternion()
		ship.velocity = Vector3.ZERO
		await _frames(4)
		_check(layout.collected.size() == i + 1 and not layout.collect_core(cell, layout.center(cell)), "自動收集核心且不重複計數")
		var guide: Array[Vector3i] = radar.get("_guide")
		if i < 2:
			_check(guide.front() == cell and guide.back() == layout.core_cells[i + 1], "收集後雷達立即指向下一枚核心")
			var caption: Label = level.get_node("Transmission/Subtitle")
			_check(caption.visible and caption.text.contains("第 %d 層" % (guide[-1].y + 1)), "核心播報字幕與雷達樓層一致")
			for step: int in range(1, guide.size()):
				_check(layout.paths[guide[step - 1]].has(guide[step]), "核心導航沿相通格移動")
		else:
			_check(guide.front() == cell and guide.back() == layout.route[-1], "核心收齊後改為撤離光流")
			_check(radar._trail.visible and radar._trail.material_override.get_shader_parameter("tint") == Color("38ff99"), "撤離光流切換綠色")
		await _reset()
		if i < 2:
			_check(gate.state == gate.State.LOCKED and ship.test_move(start, through), "收集未滿仍無法撤離")
	await _frames(95)
	_check(layout.exit_unlocked() and gate.state == gate.State.OPEN and not ship.test_move(start, through), "收齊核心後重生仍可穿過撤離門")
	var alarm: Node3D = maze.get_node("GeneratedMaze/EscapeAlarm")
	var light: OmniLight3D = alarm._lights[0]
	_check(light.light_color.r > light.light_color.b and not alarm._trim.is_empty(), "撤離門框及照明切換紅色警報")
	var subtitle: Label = level.get_node("Transmission/Subtitle")
	level._warn_drone()
	_check(subtitle.visible and subtitle.text.contains("核心回收完畢"), "撤離開始顯示繁中字幕")
	var voice_enabled: bool = Preferences.voice
	Preferences.voice = false
	layout.seconds_left = 10.0
	await _frames(3)
	_check(subtitle.text.contains("剩餘 10 秒") and not level._speaker.playing, "靜音時保留倒數字幕")
	Preferences.voice = voice_enabled
	layout.seconds_left = 9.0
	await _frames(3)
	_check(subtitle.text.contains("剩餘 9 秒"), "逐秒切換字幕")
	ship.global_transform = start
	ship.aim = ship.global_basis.get_rotation_quaternion()
	await _frames(3)
	_check(radar._trail.visible, "出口格仍顯示撤離光流")
	var phase: float = radar._trail._phase
	var energy: float = light.light_energy
	var remaining: float = layout.seconds_left
	get_tree().paused = true
	await _frames(6)
	get_tree().paused = false
	_check(phase == radar._trail._phase, "暫停時光流停止")
	_check(energy == light.light_energy, "暫停凍結警報燈")
	_check(remaining > 0.0 and layout.seconds_left == remaining, "暫停凍結撤離倒數")
	var timeout: StationLayout = StationLayout.new()
	for cell: Vector3i in timeout.core_cells:
		timeout.collect_core(cell, timeout.center(cell))
	timeout.advance_escape(timeout.seconds_left, Vector3.FORWARD, Vector3.BACK, gate.aperture)
	_check(timeout.escape == StationLayout.Escape.TIMEOUT and timeout.exit_unlocked(), "反向通過不算撤離，超時保留核心")
	ship.global_transform = gate.global_transform.translated_local(Vector3.BACK)
	ship.aim = ship.global_basis.get_rotation_quaternion()
	await _frames(3)
	ship.global_position = gate.to_global(Vector3.FORWARD)
	await _frames(3)
	_check(not radar._trail.visible, "撤離成功後光流熄滅")
	_check(subtitle.text.contains("撤離成功"), "成功訊息取代倒數字幕")
	_check(not is_instance_valid(alarm) and light.light_color.b > light.light_color.r, "撤離後清除爆炸並復原燈光")
	_check(layout.escape == StationLayout.Escape.SUCCESS and level.get_node("FlightHud/EscapeStatus").text == "撤離成功", "正向穿越出口後停止倒數並提示撤離成功")
	await _reset()
	_check(StationLayout.new().collected.is_empty(), "新迷宮重置核心")


func _test_maze() -> void:
	var maze: Node3D = level.get_node("BasaltRuin/Maze")
	var layout: StationLayout = maze.get("layout")
	var pending: Array[Vector3i] = [layout.route[0]]
	var visited: Dictionary[Vector3i, bool] = {}
	var openings: int = 0
	var shafts: int = 0
	var clear: bool = true
	var sealed: bool = true
	while not pending.is_empty():
		var cell: Vector3i = pending.pop_back()
		if visited.has(cell):
			continue
		visited[cell] = true
		for direction: Vector3i in StationLayout.DIRECTIONS:
			var other: Vector3i = cell + direction
			var start: Transform3D = maze.global_transform.translated_local(layout.center(cell))
			var motion: Vector3 = maze.global_basis * Vector3(direction) * layout.cell_size
			var blocked: bool = ship.test_move(start, motion)
			if layout.paths[cell].has(other):
				clear = clear and not blocked
				if layout.inside(other):
					pending.append(other)
				else:
					openings += 1
			else:
				sealed = sealed and blocked
	for i: int in range(1, layout.route.size()):
		var a: Vector3i = layout.route[i - 1]
		var b: Vector3i = layout.route[i]
		clear = clear and layout.paths[a].has(b)
		if a.y != b.y:
			shafts += 1
	_check(visited.size() == 75 and openings == 2, "迷宮全區連通且只有兩個對外開口")
	_check(clear and shafts >= 2, "迷宮主路、支路、升降井與出入口均可通過星艦碰撞體")
	_check(sealed, "迷宮封閉面均有碰撞")
	var gates: MultiMeshInstance3D = maze.get_node("GeneratedMaze/GateFrame")
	_check(gates.multimesh.instance_count == layout.route.size() + 1, "迷宮主路每個開口都有導航框")


func _test_station() -> void:
	var ruin: Node3D = level.get_node("BasaltRuin")
	var armor: MultiMeshInstance3D = ruin.get_node("StationArmor")
	var batch: MultiMesh = armor.multimesh
	var collisions: Array[Node] = ruin.get_node("Columns").find_children("*", "CollisionShape3D", true, false)
	# 無顯示卡模式無法從繪圖後端讀回矩陣，改核對送入批次的原始變換。
	var placements: Array[Transform3D] = ruin.get("_placements")
	var aligned: bool = batch.instance_count > 0 and batch.instance_count == collisions.size()
	var clear_channel: bool = true
	var radius: float = ruin.get("column_radius")
	var gap: float = ruin.get("gap_half_width") + ruin.get("wing_offset")
	for i: int in mini(batch.instance_count, collisions.size()):
		var piece: Transform3D = placements[i] if DisplayServer.get_name() == "headless" else batch.get_instance_transform(i)
		var collider: CollisionShape3D = collisions[i] as CollisionShape3D
		aligned = aligned and piece.origin.is_equal_approx(collider.position)
		var wing: bool = absf(piece.origin.x) >= gap + radius
		var facade: bool = absf(piece.origin.z) >= 75.0 + radius and absf(piece.origin.x) >= 15.0 + radius
		clear_channel = clear_channel and (wing or facade)
	_check(aligned, "裝甲模組與碰撞體數量及位置一致")
	_check(clear_channel, "巨構兩翼保留迷宮空間")
	var sun: DirectionalLight3D = level.get_node("Sun")
	var planet: MeshInstance3D = level.get_node("Planet/MeshInstance3D")
	var surface: ShaderMaterial = planet.material_override as ShaderMaterial
	var direction: Vector3 = surface.get_shader_parameter("sun_direction")
	_check((planet.global_basis * direction).is_equal_approx(sun.global_basis.z), "行星明暗交界跟隨恆星")


func _test_drift() -> void:
	var crate: RigidBody3D = level.get_node("Props/Crate1")
	var relic: RigidBody3D = level.get_node("Props/Core1")
	var armor: MultiMeshInstance3D = level.get_node("BasaltRuin/StationArmor")
	var beacon: ShaderMaterial = armor.get("_beacon") as ShaderMaterial
	var dust: GPUParticles3D = level.get_node("BasaltRuin/StationDust")
	var rocks: Array[Node] = level.get_node("AsteroidField").find_children("*", "AnimatableBody3D", true, false)
	_check(not rocks.is_empty(), "小隕石啟用漂浮")
	_check(dust.emitting and (dust.process_material as ParticleProcessMaterial).gravity.is_zero_approx(), "站區微塵沒有重力")
	var start: Transform3D = crate.transform
	var core_start: Vector3 = relic.position
	var rock: AnimatableBody3D = rocks[0] as AnimatableBody3D
	var rock_start: Transform3D = rock.transform
	var phase: float = beacon.get_shader_parameter("phase")
	await _frames(40)
	_check(not crate.position.is_equal_approx(start.origin) and not crate.basis.is_equal_approx(start.basis), "貨櫃漂浮並自轉")
	_check(not relic.position.is_equal_approx(core_start) and not rock.basis.is_equal_approx(rock_start.basis), "文明殘片與小隕石有動作")
	_check(not is_equal_approx(phase, beacon.get_shader_parameter("phase")), "警示燈相位前進")
	get_tree().paused = true
	phase = beacon.get_shader_parameter("phase")
	start = crate.transform
	await _frames(4)
	_check(crate.transform == start and is_equal_approx(phase, beacon.get_shader_parameter("phase")), "暫停時漂移與警示燈同步停止")
	get_tree().paused = false
	crate.apply_central_impulse(Vector3.RIGHT * crate.mass * 3.0)
	await _frames(30)
	_check(crate.position.x > start.origin.x + 0.8, "撞擊後不被拉回漂浮起點")


func _test_searchlight() -> void:
	var lamp: SpotLight3D = ship.searchlight
	_check(lamp.visible and lamp.shadow_enabled and lamp.position.z < 0.0 and lamp.basis.z.is_equal_approx(Vector3.BACK), "艦首探照燈預設朝前並投射陰影")
	_check(not InputMap.action_get_events("searchlight_toggle").is_empty(), "探照燈已綁定按鍵")
	_send_action("searchlight_toggle")
	_check(not lamp.visible, "關閉探照燈")
	ship.reset_ship()
	_check(not lamp.visible, "重置保留關燈選擇")
	_send_action("searchlight_toggle")
	_check(lamp.visible, "開啟探照燈")


func _pause_action() -> void:
	_send_action("pause_flight")


func _send_action(action: StringName) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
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
	var panel: VBoxContainer = menu.get_node("%SettingsPanel")
	var tabs: TabBar = panel.get_node("Tabs")
	tabs.current_tab = 1
	_check(panel.get_node("FlightControls").is_visible_in_tree() and not panel.get_node("Volume").visible and not hud.has_node("Root/Controls"), "飛行快捷鍵移到設定的飛行操作分頁")
	tabs.current_tab = 0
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


func _test_camera_level() -> void:
	await _reset()
	var rig: CameraRig = ship.camera_rig
	var tilted: Basis = Basis(Vector3.FORWARD, deg_to_rad(65.0))
	ship.global_basis = tilted
	ship.aim = tilted.get_rotation_quaternion()
	rig.snap()
	Input.action_press("free_look")
	await _frames(75)
	_check(rig.global_basis.y.dot(tilted.y) > 0.9999, "按住環視時不強制拉平")
	_release()
	await _frames(35)
	_check(rig.global_basis.y.dot(tilted.y) > 0.9999, "停止操作後保留回正等待時間")
	await _frames(45)
	var partial: float = rig.global_basis.y.dot(Vector3.UP)
	_check(partial > 0.55 and partial < 0.999, "鏡頭逐漸拉平而非跳轉")
	var wait_frames: int = 0
	while rig.global_basis.y.angle_to(Vector3.UP) > ship.model.level_tolerance and wait_frames < 240:
		await _frames(1)
		wait_frames += 1
	await _frames(12)
	_check(rig.global_basis.y.dot(Vector3.UP) > 0.9998 and ship.global_basis.y.dot(tilted.y) > 0.9999, "鏡頭先回正，艦體暫時保留傾角")
	await _frames(60)
	var slope: float = ship.global_basis.y.angle_to(Vector3.UP)
	_check(slope > 0.3 and slope < 1.0, "艦體延後緩慢回正")
	Input.action_press("free_look")
	await _frames(25)
	_check(is_equal_approx(ship.global_basis.y.angle_to(Vector3.UP), slope), "環視中止艦體自動回正")
	_release()
	await _frames(340)
	_check(ship.global_basis.y.dot(Vector3.UP) > 0.9999 and ship.global_basis.z.dot(tilted.z) > 0.9999, "艦體回正且航向不變")
	ship.steer(Vector2(0, -0.35 / ship.model.mouse_sensitivity))
	await _frames(80)
	_check(-ship.global_basis.z.y > 0.3 and absf(ship.global_basis.z.x) < 0.005, "鏡頭回正後上移滑鼠仍向上轉")
	await _reset()


func _test_camera_motion() -> void:
	await _reset()
	var rig: CameraRig = ship.camera_rig
	var camera: Camera3D = rig.camera
	_check(is_equal_approx(camera.fov, 75.0), "靜止視野 75 度")
	var point: Vector3 = ship.global_position - ship.global_basis.z * 15.0
	_check((-camera.global_basis.z).dot(camera.global_position.direction_to(point)) > 0.9999, "鏡頭注視前方 15 公尺")
	ship.velocity = Vector3.FORWARD * 60.0
	rig.follow(1.0 / 60.0)
	_check(camera.fov > 75.0 and camera.fov < 92.0, "高速視野平滑展開")
	for i: int in 100:
		rig.follow(1.0 / 60.0)
	_check(absf(camera.fov - 92.0) < 0.05, "高速視野上限 92 度")
	ship.velocity = Vector3.ZERO
	await _frames(100)
	_check(absf(camera.fov - 75.0) < 0.05, "停止後視野恢復")
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var slab: BoxShape3D = BoxShape3D.new()
	slab.size = Vector3(40, 40, 0.4)
	shape.shape = slab
	wall.add_child(shape)
	wall.position.z = 8.0
	level.add_child(wall)
	await _frames(5)
	_check(absf(7.8 - camera.global_position.z - 0.8) < 0.1, "牆面縮短鏡頭距離並保留緩衝")
	Input.action_press("move_back")
	var safe: bool = true
	for i: int in 50:
		await _frames(1)
		safe = safe and camera.global_position.z < 7.8
	_release()
	_check(safe, "倒車靠牆時鏡頭不穿牆")
	wall.free()
	await _reset()
	ship.steer(Vector2(0, -PI / 2.0 / ship.model.mouse_sensitivity))
	await _frames(1)
	_check(absf(rig.global_basis.z.y) < 0.5, "俯仰跟隨有阻尼")
	await _frames(130)
	_check(camera.global_basis.is_finite() and -camera.global_basis.z.y > 0.98, "垂直飛行鏡頭保持穩定")
	await _reset()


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
	_check(absf(ship.camera_rig.to_local(ship.camera_rig.camera.global_position).z - far_arm) < 0.1, "V 切換遠視角")
	_press_key(KEY_V)
	await _reset()
	var view: Transform3D = ship.camera_rig.camera.global_transform
	Input.action_press("roll_right")
	await _frames(30)
	_check(ship.camera_rig.camera.global_transform.is_equal_approx(view), "右滾轉時鏡頭位置與方向不變")
	_release()
	await _frames(60)
	_check(ship.global_basis.y.x > 0.5, "E 向右滾轉")
	_check(ship.camera_rig.camera.global_transform.is_equal_approx(view), "放開翻滾鍵後鏡頭不回彈")
	ship.steer(Vector2(0, -0.45 / ship.model.mouse_sensitivity))
	await _frames(80)
	_check((-ship.global_basis.z).y > 0.4 and absf(ship.global_basis.z.x) < 0.01, "翻滾後滑鼠上移仍朝畫面上方轉向")
	view = ship.camera_rig.camera.global_transform
	Input.action_press("roll_left")
	var steady: bool = true
	for frame: int in 200:
		await _frames(1)
		steady = steady and ship.camera_rig.camera.global_transform.is_equal_approx(view)
	_release()
	_check(steady, "仰角下 Q 連續翻滾一整圈鏡頭保持不動")
	await _reset()
	_check(ship.global_basis.is_equal_approx(Basis.IDENTITY), "重置清除翻滾角度")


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
	var rim: MeshInstance3D = port.get_node("NozzleRim")
	var glow: StandardMaterial3D = rim.get_active_material(0) as StandardMaterial3D
	var idle_glow: float = glow.emission_energy_multiplier
	_check(starboard.has_node("NozzleRim") and glow.emission_enabled, "雙噴口光環啟用")
	var idle: float = float(material.get_shader_parameter("extension"))
	var phase_start: float = float(material.get_shader_parameter("flow_phase"))
	Input.action_press("move_forward")
	await _frames(60)
	_check(glow.emission_energy_multiplier > idle_glow, "噴口亮度隨推力提高")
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
	_send_action("searchlight_toggle")
	_check(not ship.searchlight.visible, "失效時熄燈並鎖定開關")
	await _frames(5)
	_check(not port.visible and not starboard.visible, "艦體失效熄滅雙尾焰")
	await _reset()
	_check(port.visible and starboard.visible and float(fleet.get("thrust_level")) < 0.01, "重生重置尾焰")


func _test_hull_fit() -> void:
	await _reset()
	# 折疊 GLB 排除尾焰後的六向半徑。牆內面距中心 4 公尺，容許 3 公分誤差。
	var axes: Array[Vector3] = [Vector3.LEFT, Vector3.RIGHT, Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK]
	var radii: Array[float] = [1.439, 1.439, 0.358, 0.358, 2.1, 2.1]
	var labels: Array[String] = ["左翼", "右翼", "艦頂", "艦底", "艦首", "引擎尾端"]
	var walls: StaticBody3D = StaticBody3D.new()
	for axis: Vector3 in axes:
		var surface: CollisionShape3D = CollisionShape3D.new()
		var slab: BoxShape3D = BoxShape3D.new()
		slab.size = Vector3.ONE * 8.0 - axis.abs() * 7.8
		surface.shape = slab
		surface.position = axis * 4.1
		walls.add_child(surface)
	level.add_child(walls)
	await _frames(2)
	for i: int in axes.size():
		var travel: float = 4.0 - radii[i]
		var early: bool = ship.test_move(ship.global_transform, axes[i] * (travel - 0.03))
		var contact: bool = ship.test_move(ship.global_transform, axes[i] * (travel + 0.03))
		_check(not early and contact, "碰撞外形符合折疊模型：" + labels[i])
	ship._set_bank(deg_to_rad(ship.model.bank_degrees))
	_check(not ship.test_move(ship.global_transform, Vector3.UP * 3.5), "視覺側傾不擴大碰撞範圍")
	ship._set_bank(0.0)
	Input.action_press("roll_right")
	await _frames(26)
	_release()
	_check(ship.test_move(ship.global_transform, Vector3.UP * 3.5), "實際翻滾時上翼尖可碰到天花板")
	ship.reset_ship()
	_check(not ship.test_move(ship.global_transform, Vector3.UP * 3.5), "重置後碰撞外形回正")
	walls.free()

	# 以小探針取代整面牆，檢查長方盒會誤判的空隙。
	var probe: StaticBody3D = StaticBody3D.new()
	var tip: CollisionShape3D = CollisionShape3D.new()
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = 0.04
	tip.shape = ball
	probe.add_child(tip)
	probe.position = Vector3(0, 0, -5)
	level.add_child(probe)
	await _frames(2)
	var start: Transform3D = Transform3D(Basis.IDENTITY, probe.position + Vector3(1.0, 0, 2.5))
	_check(not ship.test_move(start, Vector3.FORWARD * 0.85), "艦首兩旁保留收窄空間")
	start.origin = probe.position - Vector3(0, 0.06, 2.5)
	_check(not ship.test_move(start, Vector3.BACK * 0.72), "雙引擎間保留空隙")
	start.origin.x += 0.61
	_check(ship.test_move(start, Vector3.BACK * 0.72), "引擎噴口實體可碰撞")
	probe.free()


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
	crate.add_child(preload("res://scripts/levels/environment/zero_g_drifter.gd").new())
	core.add_child(preload("res://scripts/levels/environment/zero_g_drifter.gd").new())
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
	_check(ship.searchlight.visible, "重生後恢復照明")
	_check(not ship.get_node("HitFeedback").is_processing(), "重生後無殘留受擊警報")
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
