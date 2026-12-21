extends Control
## 暫時的起始畫面：確認專案能執行，並示範航行規則。
## 之後會由 A1.1 登入／主選單取代。

const TASK_LABELS := {
	"small": "小型",
	"medium": "中型",
	"large": "大型",
}

var _status := Label.new()


func _ready() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)

	var title := Label.new()
	title.text = "ORVECT｜現實自律 × 星際冒險"
	title.add_theme_font_size_override("font_size", 28)
	box.add_child(title)
	box.add_child(_status)

	for task_size: String in TASK_LABELS:
		var button := Button.new()
		button.text = "完成%s任務（+%d 燃料）" % [TASK_LABELS[task_size], int(GameState.rules.fuel_by_size[task_size])]
		button.pressed.connect(GameState.complete_task.bind(task_size))
		box.add_child(button)

	var day_button := Button.new()
	day_button.text = "進入新的一天"
	day_button.pressed.connect(GameState.start_new_day)
	box.add_child(day_button)

	var flight_button := Button.new()
	flight_button.text = "進入飛行測試（A1.4）"
	flight_button.pressed.connect(_on_flight_test_pressed)
	box.add_child(flight_button)

	GameState.voyage_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var rules = GameState.rules
	var next: Dictionary = rules.next_waypoint(GameState.total_fuel)
	var next_text := "已抵達第一幕全部航點"
	if not next.is_empty():
		next_text = "下一航點：%s（還差 %d 燃料）" % [next["name"], int(next["fuel"]) - GameState.total_fuel]
	_status.text = "累計燃料：%d\n航行距離：%d 公里\n今日計入距離：%d / %d 燃料\n%s" % [
		GameState.total_fuel,
		rules.distance_km(GameState.total_fuel),
		GameState.counted_today,
		rules.daily_distance_cap,
		next_text,
	]


func _on_flight_test_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/levels/flight_test.tscn")
