extends Node
## 序章進度與機庫場景測試：godot --headless --path game res://tests/test_prologue.tscn
## 掛載於測試根節點 Node，無需預設子節點。動態載入的機庫需包含 Mechanism 音效播放器。
## 只使用 user://test_prologue/，不會碰到玩家的存檔。

const GameStateScript := preload("res://scripts/autoload/game_state.gd")
const DIR: String = "user://test_prologue"
const PATH: String = DIR + "/save.json"

var failures: int = 0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	_clean()

	var state: Node = _start()
	_check(not state.is_ai_awake() and state.repaired_parts.is_empty(), "新存檔：AI 核心尚未喚醒")
	_check(not state.repair_part("hull"), "AI 核心喚醒前不能修船體")
	_check(not FileAccess.file_exists(PATH), "修復失敗不會存檔")
	_check(state.repair_part("ai_core"), "可以喚醒 AI 核心")
	_check(not state.repair_part("ai_core"), "不能重複喚醒")
	_check(not state.repair_part("power") and state.repaired_parts.size() == 1, "材料不足不能修")
	for task_size: String in ["large", "medium", "small", "large"]:
		state.add_task("測試任務", task_size)
	state.finish_task(0)
	_check(state.repair_materials == 5, "大型任務給 5 份材料")
	state.finish_task(0)
	_check(state.repair_materials == 5, "同一任務不能重複領材料")
	state.finish_task(1)
	state.finish_task(2)
	_check(state.repair_materials == 8, "中型與小型任務給 2 份和 1 份")
	state.finish_task(3)
	_check(state.repair_materials == 10 and state.materials_today == 10, "每日最多取得 10 份")
	state = _start()
	_check(state.repair_materials == 10 and state.materials_today == 10, "重新啟動後保留材料與今日取得量")
	_check(state.repair_part("power") and state.repair_materials == 0, "材料足夠時修復並扣除材料")
	state.add_task("額外任務", "small")
	state.finish_task(4)
	_check(state.repair_materials == 0, "花掉材料後，當日上限不會重算")
	state = _start()
	_check(state.is_ai_awake() and state.repaired_parts.size() == 2 and state.repaired_parts[0] == "ai_core" and state.repaired_parts[1] == "power", "重新啟動後保留序章進度")

	state.today_source = func() -> String: return "2027-01-01"
	state.check_date()
	state.add_task("隔日任務", "medium")
	state.finish_task(state.tasks.size() - 1)
	_check(state.repair_materials == 2 and state.materials_today == 2, "換日後可再取得材料")

	_write(PATH, '{"version":1,"voyage":{"total_fuel":40,"counted_today":0,"progress_date":"2026-12-31"}}')
	state = _start()
	_check(state.total_fuel == 40 and state.repaired_parts.is_empty(), "沒有序章欄位的舊存檔可以讀取")

	for broken: String in ['{"repaired":["hull"]}', '{"repaired":["ai_core","ai_core"]}', '{"repaired":"ai_core"}', '[]', '{"repaired":["ai_core"],"materials":-1}', '{"repaired":["ai_core"],"materials_today":99}']:
		_clean()
		_write(PATH, '{"version":1,"voyage":{"total_fuel":0,"counted_today":0,"progress_date":"2026-12-31"},"prologue":%s}' % broken)
		state = _start()
		_check(state.repaired_parts.is_empty(), "拒絕不合理的序章紀錄 " + broken)

	# 機庫場景：使用自動載入的 GameState，先換成測試存檔。
	_clean()
	GameState.open_save(PATH)
	var hangar: Node3D = (load("res://scenes/levels/hangar.tscn") as PackedScene).instantiate() as Node3D
	add_child(hangar)
	await get_tree().process_frame
	_check(hangar.get_node_or_null("StarterShip") != null, "機庫裡有餘燼號")
	var wrong: Array[String] = []
	for node: Node in hangar.get_node("StarterShip").find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		for surface: int in range(mesh.get_surface_count()):
			var material: BaseMaterial3D = mesh.surface_get_material(surface) as BaseMaterial3D
			# 顏色貼圖若同時當成法線貼圖，Godot 壓縮時會丟掉藍色，灰色會變成黃綠色。
			if material != null and material.normal_texture != null and material.normal_texture == material.albedo_texture:
				if not wrong.has(material.resource_name):
					wrong.append(material.resource_name)
	_check(wrong.is_empty(), "機庫材質沒有把顏色貼圖當成法線貼圖 " + str(wrong))
	hangar.call("_on_part_pressed", "ai_core")
	_check(GameState.is_ai_awake(), "在機庫按下 AI 核心會喚醒")
	while int(hangar.get("_line_index")) >= 0:
		hangar.call("_next_line")
	_check((hangar.get("_part_buttons") as Dictionary)["ai_core"].theme_type_variation == &"", "喚醒後 AI 核心和其他列用同樣的字體大小")
	hangar.call("_on_part_pressed", "hull")
	_check(not GameState.repaired_parts.has("hull"), "材料不足時按船體不會修復")
	GameState.repair_materials = GameState.prologue_rules.material_cost("hull")
	hangar.call("_on_part_pressed", "hull")
	_check(GameState.repaired_parts.has("hull") and GameState.repair_materials == 0, "材料足夠時按船體完成修復")
	_check((hangar.get("_materials") as Label).text.contains("0 份"), "機庫顯示目前的材料數量")
	var panel: Control = hangar.get("_panel") as Control
	var repair: Node3D = hangar.get("_hull_repair") as Node3D
	var view: Camera3D = hangar.get("camera") as Camera3D
	var subtitle: Label = hangar.get("_subtitle") as Label
	var home: Vector3 = hangar.OVERVIEW_POSITION
	_check(repair.active and not panel.visible, "修好船體後開始演出並收起清單")
	repair.skip()
	_check(repair.active, "剛開始時連點不會跳過演出")
	repair.advance(2.5)
	_check(subtitle.text == "左翼外板已鬆脫。" and view.position.distance_to(home) > 10.0, "鏡頭移到左翼並顯示第一句字幕")
	var plate: MeshInstance3D = repair.get("_wing").plate as MeshInstance3D
	var seat: Transform3D = (hangar.get_node("StarterShip").find_child("EmberWings", true, false) as Node3D).global_transform
	_check(plate.mesh != null and plate.mesh.get_surface_count() == 4, "左翼的 EMBER 外板可以從模型拆下")
	repair.advance(1.7)
	_check(plate.global_position.y > seat.origin.y + 1.5 and repair.tip_position().distance_to(repair.call("_tip_target")) < 0.05, "機械臂夾起舊外板，外板跟著工具移動")
	_check(repair.get("_wing").has_node("WingCircuitBay"), "外板下方已載入獨立的電路艙")
	_check(repair.get("_contact").visible and repair.weld_count == 0, "接頭閃光不計入焊接")
	_check(plate.get_surface_override_material(0) != null, "拆下的是舊外板")
	repair.advance(1.8)
	repair.advance(2.6)
	_check(plate.global_transform.is_equal_approx(seat) and plate.get_surface_override_material(0) == null, "新外板裝回原位")
	for _step: int in range(29):
		repair.advance(0.1)
		if repair.weld_count == 2 and repair.time < 10.6:
			_check(repair.tip_position().distance_to(repair.call("_tip_target")) < 0.05, "焊接時工具停在外板邊緣")
	_check(not repair.get("_contact").visible, "外板蓋回後接頭熄滅")
	_check(repair.weld_count == 3, "焊光亮三次")
	for _step: int in range(50):
		repair.advance(0.1)
	_check(not repair.active and panel.visible and subtitle.text == "艦體密封正常。" and view.position.is_equal_approx(home), "演出結束後回到全景並顯示清單")
	hangar.call("_play_hull_repair")
	repair.advance(1.5)
	repair.skip()
	_check(plate.global_transform.is_equal_approx(seat) and plate.get_surface_override_material(0) == null, "跳過後外板也已裝好")
	_check(not repair.active and panel.visible and view.position.is_equal_approx(home) and is_equal_approx(view.h_offset, hangar.OVERVIEW_OFFSET), "重播時可以跳過，鏡頭回到全景")
	_check(GameState.repair_materials == 0 and GameState.repaired_parts.size() == 2, "重播不會改變進度")
	panel.show()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(panel.get_global_rect().end.x <= get_viewport().get_visible_rect().size.x, "修復清單沒有超出畫面右側")
	# 快速跳過播報會在同一幀連續跳轉音效，等音訊執行緒回收播放實例再退出。
	(hangar.get_node("Mechanism") as AudioStreamPlayer).stop()
	hangar.queue_free()
	await get_tree().process_frame
	await get_tree().create_timer(0.15, true, false, true).timeout

	_clean()
	print("PASS" if failures == 0 else "FAILED: %d" % failures)
	get_tree().quit(failures)


func _start() -> Node:
	var state: Node = GameStateScript.new()
	state.today_source = func() -> String: return "2026-12-31"
	state.open_save(PATH)
	tree_exiting.connect(state.free)
	return state


func _write(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _clean() -> void:
	for file: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + "/" + file)


func _check(condition: bool, label: String) -> void:
	print(("ok   " if condition else "FAIL ") + label)
	if not condition:
		failures += 1
