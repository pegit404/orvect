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
@onready var title_input: LineEdit = %TitleInput
@onready var repeat_daily: CheckBox = %RepeatDaily
@onready var task_size_picker: OptionButton = %TaskSize
@onready var task_list: ItemList = %TaskList
@onready var show_deleted: Button = %ShowDeleted
@onready var change_deleted: Button = %ChangeDeleted
@onready var edit_dialog: ConfirmationDialog = %EditDialog
@onready var edit_title: LineEdit = %EditTitle
@onready var edit_size: OptionButton = %EditSize
@onready var edit_daily: CheckBox = %EditDaily
var editing_index: int = -1
const SIZE_LABELS: Dictionary = {"small": "小型", "medium": "中型", "large": "大型"}


@onready var subtitle: Label = %AiSubtitle
@onready var voice: CheckButton = %Voice
var voice_id: String = ""


func _ready() -> void:
	(%OpenMap as Button).pressed.connect(%StarMap.open_map)
	GameState.ensure_starter_tasks()
	_setup_broadcast()
	(%Options as Button).pressed.connect(_open_preferences)
	for key: String in SIZE_LABELS:
		for picker: OptionButton in [task_size_picker, edit_size]:
			picker.add_item("%s　%d 燃料" % [SIZE_LABELS[key], GameState.rules.fuel_by_size[key]])
			picker.set_item_metadata(picker.item_count - 1, key)
	(%EditTask as Button).pressed.connect(_open_editor)
	edit_title.text_changed.connect(_validate_edit)
	edit_dialog.confirmed.connect(_save_edit)
	(%OpenTasks as Button).pressed.connect(_open_tasks)
	(%AddTask as Button).pressed.connect(_add_task)
	title_input.text_changed.connect(_update_add_button)
	title_input.text_submitted.connect(_add_task.unbind(1))
	task_list.item_selected.connect(_select_task)
	show_deleted.toggled.connect(_refresh.unbind(1))
	change_deleted.pressed.connect(_change_deleted)
	(%FinishTask as Button).pressed.connect(_finish_task)
	# 正常換日依電腦日期自動處理；這個按鈕只在開發版顯示。
	(%NewDay as Button).visible = OS.is_debug_build()
	(%NewDay as Button).pressed.connect(GameState.start_new_day)
	(%Launch as Button).pressed.connect(_on_flight_test_pressed)
	(%Prologue as Button).pressed.connect(_on_prologue_pressed)
	GameState.voyage_changed.connect(_refresh)
	GameState.period_changed.connect(_refresh_event)
	(%DailyEvent as Button).pressed.connect(_open_event)
	GameState.save_status_changed.connect(save_status.set_text)
	save_status.text = GameState.save_message
	_refresh()


func _open_preferences() -> void:
	(%PreferencesDialog as AcceptDialog).popup_centered_clamped(Vector2i(420, 380))


func _setup_broadcast() -> void:
	var messages: Dictionary = GameState.rules.ai_messages
	var charged: bool = GameState.rules.event_ready(GameState.counted_today, GameState.current_period, GameState.seen_events)
	subtitle.text = "艦載 AI　" + ("充能完畢，可查看星際事件。" if charged else str(messages.idle))
	if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		var voices: PackedStringArray = DisplayServer.tts_get_voices_for_language("zh")
		if not voices.is_empty():
			voice_id = voices[0]
	voice.disabled = voice_id.is_empty()
	if voice.disabled:
		voice.text = "僅字幕"
		voice.tooltip_text = "未偵測到系統中文語音"
	voice.set_pressed_no_signal(Preferences.voice and not voice.disabled)
	voice.toggled.connect(_toggle_voice)


func _toggle_voice(enabled: bool) -> void:
	Preferences.voice = enabled
	Preferences.commit()
	if not enabled and not voice_id.is_empty():
		DisplayServer.tts_stop()


func _announce(message: String) -> void:
	subtitle.text = "艦載 AI　" + message
	if voice.button_pressed and Preferences.volume > 0 and not voice_id.is_empty():
		DisplayServer.tts_stop()
		DisplayServer.tts_speak(message, voice_id, Preferences.volume)


func _exit_tree() -> void:
	if not voice_id.is_empty():
		DisplayServer.tts_stop()


func _open_tasks() -> void:
	show_deleted.button_pressed = false
	GameState.check_date()
	(%Tasks as AcceptDialog).popup_centered_clamped(Vector2i(480, 400))
	title_input.grab_focus()


func _update_add_button(value: String) -> void:
	(%AddTask as Button).disabled = value.strip_edges().is_empty()


func _add_task() -> void:
	var key: String = task_size_picker.get_item_metadata(task_size_picker.selected)
	if GameState.add_task(title_input.text, key, repeat_daily.button_pressed):
		repeat_daily.button_pressed = false
		title_input.clear()
		_update_add_button("")
		title_input.grab_focus()


func _process(delta: float) -> void:
	turntable.rotate_y(TURN_SPEED * delta)


func _select_task(row: int) -> void:
	var index: int = task_list.get_item_metadata(row)
	(%FinishTask as Button).disabled = show_deleted.button_pressed or GameState.tasks[index].get("completed", false)
	change_deleted.disabled = false
	(%EditTask as Button).disabled = show_deleted.button_pressed


func _open_editor() -> void:
	var selected: PackedInt32Array = task_list.get_selected_items()
	if selected.is_empty() or show_deleted.button_pressed:
		return
	editing_index = task_list.get_item_metadata(selected[0])
	var task: Dictionary = GameState.tasks[editing_index]
	edit_title.text = task.title
	edit_size.select(SIZE_LABELS.keys().find(task.size))
	edit_daily.button_pressed = task.get("daily", false)
	_validate_edit(edit_title.text)
	edit_dialog.popup_centered_clamped(Vector2i(380, 240))
	edit_title.grab_focus()


func _validate_edit(value: String) -> void:
	edit_dialog.get_ok_button().disabled = value.strip_edges().is_empty()


func _save_edit() -> void:
	var key: String = edit_size.get_item_metadata(edit_size.selected)
	if GameState.edit_task(editing_index, edit_title.text, key, edit_daily.button_pressed):
		(%TaskResult as Label).text = "已修改任務 · " + GameState.save_message
	else:
		(%TaskResult as Label).text = "無法修改，請重新選取今天的任務"


func _change_deleted() -> void:
	var selected: PackedInt32Array = task_list.get_selected_items()
	if selected.is_empty():
		return
	var index: int = task_list.get_item_metadata(selected[0])
	var deleting: bool = not show_deleted.button_pressed
	if GameState.set_task_deleted(index, deleting):
		var message: String = "已刪除，可在「已刪除」復原" if deleting else "已復原至今日任務"
		(%TaskResult as Label).text = message + " · " + GameState.save_message


func _finish_task() -> void:
	var selected: PackedInt32Array = task_list.get_selected_items()
	if selected.is_empty():
		return
	var index: int = task_list.get_item_metadata(selected[0])
	var added: int = GameState.finish_task(index)
	if added < 0:
		return
	_announce(GameState.rules.task_announcement(added, GameState.counted_today))
	(%TaskResult as Label).text = subtitle.text + " · " + GameState.save_message


func _refresh_event() -> void:
	var button: Button = %DailyEvent
	var period: String = GameState.current_period
	var label: String = GameState.rules.daily_events[period].label
	var remaining: int = GameState.rules.daily_distance_cap - GameState.counted_today
	button.disabled = not GameState.rules.event_ready(GameState.counted_today, period, GameState.seen_events)
	var status: String = "查看事件"
	if GameState.seen_events.has(period):
		status = "已結算"
	elif remaining > 0:
		status = "還差 %d 燃料" % remaining
	button.text = "%s星際事件　%s" % [label, status]


func _open_event() -> void:
	var event: Dictionary = GameState.trigger_daily_event(GameState.current_period)
	if event.is_empty():
		return
	var dialog: AcceptDialog = %EventDialog
	dialog.title = event.title
	_announce(GameState.rules.ai_messages[GameState.current_period])
	dialog.dialog_text = subtitle.text + "\n\n" + event.text
	dialog.popup_centered_clamped(Vector2i(480, 260))


func _refresh() -> void:
	_refresh_event()
	task_list.clear()
	(%FinishTask as Button).disabled = true
	var deleted_view: bool = show_deleted.button_pressed
	(%EditTask as Button).visible = not deleted_view
	(%EditTask as Button).disabled = true
	title_input.visible = not deleted_view
	task_size_picker.get_parent().visible = not deleted_view
	(%FinishTask as Button).visible = not deleted_view
	change_deleted.disabled = true
	change_deleted.text = "復原" if deleted_view else "刪除"
	(%TaskResult as Label).text = "選取今天刪除的任務即可復原" if deleted_view else "選取任務後可完成或刪除"
	var progress: Dictionary = GameState.rules.task_progress(GameState.tasks, GameState.progress_date)
	var summary: String = "今日尚無任務"
	if progress.total > 0:
		summary = "今日達成率　%d%%　（%d / %d 項）" % [roundi(progress.rate * 100.0), progress.completed, progress.total]
	(%TaskProgress as Label).text = summary
	var shield: Dictionary = GameState.rules.shield_progress(GameState.tasks, GameState.progress_date)
	var rate_text: String = "尚無任務"
	if shield.total > 0:
		rate_text = "%d%%（%d / %d）" % [floori(shield.completed * 100.0 / shield.total), shield.completed, shield.total]
	(%ShieldProgress as Label).text = "自律護盾 %d 層　近 %d 日 %s" % [shield.layers, GameState.rules.shield_days, rate_text]
	(%Tasks as AcceptDialog).title = "今日任務清單　" + summary
	var deleted_count: int = 0
	for index: int in range(GameState.tasks.size()):
		var task: Dictionary = GameState.tasks[index]
		if task.date != GameState.progress_date:
			continue
		var deleted: bool = task.get("deleted", false)
		if deleted:
			deleted_count += 1
		if deleted == deleted_view:
			var done: bool = task.get("completed", false)
			var prefix: String = "已完成　" if done else ""
			if task.get("daily", false):
				prefix += "每日　"
			var row: int = task_list.add_item("%s%s　%s" % [prefix, SIZE_LABELS[task.size], task.title])
			task_list.set_item_metadata(row, index)
	show_deleted.text = "返回今日任務" if deleted_view else "已刪除（%d）" % deleted_count
	(%OpenTasks as Button).text = "今日任務清單　＋ 新增"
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
