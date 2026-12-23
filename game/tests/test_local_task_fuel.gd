extends SceneTree
## GDD 09 第一階段的單機驗收。以 --script 執行，無需掛載或子節點。
## 使用自動載入的 GameState。讀回同一份存檔只驗證本機持久性。

const PATH: String = "user://test_local_task_fuel.json"
var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_clean()
	var state: Node = root.get_node("GameState")
	state.today_source = func() -> String: return "2026-12-22"
	state.open_save(PATH)
	_check(state.add_task("閱讀", "large"), "建立大型任務")
	_check(state.add_task("散步", "medium"), "建立第一筆中型任務")
	_check(state.add_task("整理", "medium"), "建立第二筆中型任務")
	_check(state.add_task("澆花", "small"), "建立小型任務")
	_check(state.finish_task(0) == 50, "首筆核發 50")
	state.open_save(PATH)
	_check(state.finish_task(0) < 0 and state.counted_today == 50 and state.total_fuel == 50,
			"未滿額時讀檔重送不重發")
	_check(state.finish_task(1) == 25 and state.counted_today == 75, "第二筆累計 75")
	_check(state.finish_task(2) == 25 and state.counted_today == 100, "第三筆累計 100")
	_check(state.finish_task(2) < 0, "滿額後拒絕重送")
	_check(state.finish_task(3) == 0, "滿額後完成小型任務不再發放")
	state.open_save(PATH)
	_check(state.counted_today == 100 and state.total_fuel == 100, "讀檔後今日及累計仍為 100")
	_check(state.tasks.size() == 4 and state.tasks[3].completed, "保留滿額後的完成紀錄")
	_clean()
	print("PASS" if failures == 0 else "FAILED: %d" % failures)
	quit(failures)


func _check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
	print(("ok   " if condition else "FAIL ") + label)


func _clean() -> void:
	for path: String in [PATH, "user://test_local_task_fuel.backup.json", "user://test_local_task_fuel.tmp.json"]:
		if FileAccess.file_exists(path):
			_check(DirAccess.remove_absolute(path) == OK, "清除測試檔案")
