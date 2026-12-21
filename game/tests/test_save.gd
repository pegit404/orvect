extends Node
## 存檔測試：godot --headless --path game res://tests/test_save.tscn
## 只使用 user://test_save/，不會碰到玩家的存檔。

const GameStateScript := preload("res://scripts/autoload/game_state.gd")
const DIR: String = "user://test_save"
const PATH: String = DIR + "/save.json"
const BACKUP: String = DIR + "/save.backup.json"
const TEMP: String = DIR + "/save.tmp.json"

var failures: int = 0
var today: String = "2026-12-31"


func _ready() -> void:
	var real_before: String = _fingerprint()
	DirAccess.make_dir_recursive_absolute(DIR)
	_clean()

	var state: Node = _start()
	_check(state.total_fuel == 0 and not FileAccess.file_exists(PATH), "沒有存檔時從零開始，且不先寫檔")
	state.complete_task("large")
	state.complete_task("medium")
	state = _start()
	_check(state.total_fuel == 75 and state.counted_today == 75, "重新啟動後保留進度")
	_check(typeof(state.total_fuel) == TYPE_INT, "讀回後仍是整數")
	_check(state.complete_task("large") == 25 and state.total_fuel == 100, "重新啟動不能繞過每日上限")

	today = "2027-01-01"
	state.check_date()
	_check(state.counted_today == 0 and state.total_fuel == 100, "遊戲開著跨年換日，累計不變")
	state = _start()
	_check(state.counted_today == 0, "關閉期間換日")
	state.complete_task("large")
	today = "2026-12-31"
	state = _start()
	_check(state.counted_today == 50, "時鐘調回過去不歸零")
	today = "2027-01-01"

	_write(PATH, "{ 壞掉")
	state = _start()
	_check(state.total_fuel == 100, "正式檔損壞時讀取備份")
	_check(_damaged_count() == 1, "損壞的檔案保留")
	state.complete_task("small")
	state = _start()
	_check(state.total_fuel == 110 and state.save_message == "已讀取上次進度", "復原後可正常存檔")

	DirAccess.rename_absolute(PATH, TEMP)
	state = _start()
	_check(state.total_fuel == 110, "寫入中斷時讀取暫存檔")
	state.complete_task("small")

	for broken: String in ["-5", "1.5", "\"10\"", "null"]:
		_clean()
		_write(PATH, '{"version":1,"voyage":{"total_fuel":%s,"counted_today":0,"progress_date":"2027-01-01"}}' % broken)
		state = _start()
		_check(state.total_fuel == 0 and _damaged_count() == 1, "拒絕不合理的燃料值 " + broken)

	_clean()
	var newer: String = '{"version":99,"voyage":{}}'
	_write(PATH, newer)
	state = _start()
	state.complete_task("large")
	_check(FileAccess.get_file_as_string(PATH) == newer, "不覆寫較新版本的存檔")

	_clean()
	DirAccess.make_dir_recursive_absolute(TEMP)
	state = _start()
	state.complete_task("small")
	_check(state.save_message.begins_with("儲存失敗") and state.total_fuel == 10, "寫入失敗會告知，遊戲可繼續")
	DirAccess.remove_absolute(TEMP)
	state.complete_task("small")
	_check(_start().total_fuel == 20, "排除問題後可再次存檔")

	_clean()
	DirAccess.remove_absolute(DIR)
	_check(_fingerprint() == real_before, "玩家存檔未被更動")
	print("PASS" if failures == 0 else "FAILED: %d" % failures)
	get_tree().quit(failures)


## 建立全新的狀態物件並從磁碟讀取，等同重新啟動遊戲。
func _start() -> Node:
	var state: Node = GameStateScript.new()
	state.today_source = func() -> String: return today
	state.open_save(PATH)
	tree_exiting.connect(state.free)
	return state


func _fingerprint() -> String:
	return FileAccess.get_md5("user://save.json") if FileAccess.file_exists("user://save.json") else "none"


func _write(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _damaged_count() -> int:
	var count: int = 0
	for file: String in DirAccess.get_files_at(DIR):
		count += 1 if file.contains(".damaged-") else 0
	return count


func _clean() -> void:
	for file: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + "/" + file)


func _check(condition: bool, label: String) -> void:
	print(("ok   " if condition else "FAIL ") + label)
	if not condition:
		failures += 1
