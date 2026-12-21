extends Node
## 起始畫面測試：godot --headless --path game res://tests/test_main_menu.tscn

var failures: int = 0


func _ready() -> void:
	var menu: Control = (load("res://scenes/main/main.tscn") as PackedScene).instantiate() as Control
	add_child(menu)
	_press(menu, "%SmallTask")
	_press(menu, "%MediumTask")
	_check(_text(menu, "%FuelValue") == "35", "完成小型與中型任務後累計 35")
	_check(_text(menu, "%DistanceValue") == "350 公里", "距離為 350 公里")
	_check(_text(menu, "%WaypointValue") == "月球，還差 265 燃料", "下一航點為月球")
	_press(menu, "%LargeTask")
	_press(menu, "%LargeTask")
	_check(_text(menu, "%TodayValue") == "100 / 100 燃料", "每日上限為 100")
	_check(is_equal_approx((menu.get_node("%TodayBar") as ProgressBar).value, 100.0), "進度條滿格")
	_press(menu, "%NewDay")
	_check(_text(menu, "%TodayValue") == "0 / 100 燃料" and _text(menu, "%FuelValue") == "100", "換日只重置今日量")
	_check((menu.get_node("%Launch") as Button).pressed.get_connections().size() == 1, "飛行測試按鈕已連接")
	print("PASS" if failures == 0 else "FAILED: %d" % failures)
	get_tree().quit(failures)


func _press(menu: Control, path: String) -> void:
	(menu.get_node(path) as Button).pressed.emit()


func _text(menu: Control, path: String) -> String:
	return (menu.get_node(path) as Label).text


func _check(condition: bool, label: String) -> void:
	print(("ok   " if condition else "FAIL ") + label)
	if not condition:
		failures += 1
