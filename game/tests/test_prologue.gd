extends Node
## 序章進度與機庫場景測試：godot --headless --path game res://tests/test_prologue.tscn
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
	_check(state.repair_part("engine"), "喚醒後可以修其他系統")
	state = _start()
	_check(state.is_ai_awake() and state.repaired_parts.size() == 2 and state.repaired_parts[0] == "ai_core" and state.repaired_parts[1] == "engine", "重新啟動後保留序章進度")

	_write(PATH, '{"version":1,"voyage":{"total_fuel":40,"counted_today":0,"progress_date":"2026-12-31"}}')
	state = _start()
	_check(state.total_fuel == 40 and state.repaired_parts.is_empty(), "沒有序章欄位的舊存檔可以讀取")

	for broken: String in ['{"repaired":["hull"]}', '{"repaired":["ai_core","ai_core"]}', '{"repaired":"ai_core"}', '[]']:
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
	hangar.call("_on_part_pressed", "ai_core")
	_check(GameState.is_ai_awake(), "在機庫按下 AI 核心會喚醒")
	hangar.queue_free()
	GameState.open_save("user://save.json")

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
