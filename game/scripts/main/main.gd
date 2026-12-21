extends Control
## 暫時的起始畫面：示範航行規則，並進入飛行測試或序章機庫。之後會由 A1.1 登入／主選單取代。
## 掛載於 Control。子節點見 scenes/main/main.tscn；外觀由 assets/theme/orvect_theme.tres 控制。

const FLIGHT_SCENE: String = "res://scenes/levels/flight_test.tscn"
const PROLOGUE_SCENE: String = "res://scenes/levels/hangar.tscn"
## 展示星艦的旋轉速度（弧度／秒），純展示用。
const TURN_SPEED: float = 0.1

@onready var turntable: Node3D = %Turntable
@onready var fuel_value: Label = %FuelValue
@onready var distance_value: Label = %DistanceValue
@onready var waypoint_value: Label = %WaypointValue
@onready var today_value: Label = %TodayValue
@onready var today_bar: ProgressBar = %TodayBar
@onready var save_status: Label = %SaveStatus


func _ready() -> void:
	_setup_task(%SmallTask, "small", "小型任務")
	_setup_task(%MediumTask, "medium", "中型任務")
	_setup_task(%LargeTask, "large", "大型任務")
	# 正常換日依電腦日期自動處理；這個按鈕只在開發版顯示。
	(%NewDay as Button).visible = OS.is_debug_build()
	(%NewDay as Button).pressed.connect(GameState.start_new_day)
	(%Launch as Button).pressed.connect(_on_flight_test_pressed)
	(%Prologue as Button).pressed.connect(_on_prologue_pressed)
	GameState.voyage_changed.connect(_refresh)
	GameState.save_status_changed.connect(save_status.set_text)
	save_status.text = GameState.save_message
	_refresh()


func _process(delta: float) -> void:
	turntable.rotate_y(TURN_SPEED * delta)


func _setup_task(button: Button, task_size: String, label: String) -> void:
	button.text = "%s　+%d 燃料" % [label, int(GameState.rules.fuel_by_size[task_size])]
	button.pressed.connect(GameState.complete_task.bind(task_size))


func _refresh() -> void:
	var next: Dictionary = GameState.rules.next_waypoint(GameState.total_fuel)
	fuel_value.text = str(GameState.total_fuel)
	distance_value.text = "%d 公里" % GameState.rules.distance_km(GameState.total_fuel)
	today_value.text = "%d / %d 燃料" % [GameState.counted_today, GameState.rules.daily_distance_cap]
	today_bar.max_value = GameState.rules.daily_distance_cap
	today_bar.value = GameState.counted_today
	if next.is_empty():
		waypoint_value.text = "第一幕航點全部抵達"
	else:
		waypoint_value.text = "%s，還差 %d 燃料" % [next["name"], int(next["fuel"]) - GameState.total_fuel]


func _on_flight_test_pressed() -> void:
	get_tree().change_scene_to_file(FLIGHT_SCENE)


func _on_prologue_pressed() -> void:
	get_tree().change_scene_to_file(PROLOGUE_SCENE)
