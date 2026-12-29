extends Node
## 起始畫面測試：godot --headless --path game res://tests/test_main_menu.tscn

const TEST_SAVE: String = "user://test_menu.json"

var failures: int = 0


func _ready() -> void:
	GameState.hour_source = func() -> int: return 6
	# 改用測試專用存檔，不碰玩家進度。
	_remove_test_save()
	GameState.today_source = func() -> String: return "2026-12-31"
	GameState.open_save(TEST_SAVE)
	var menu: Control = (load("res://scenes/main/main.tscn") as PackedScene).instantiate() as Control
	add_child(menu)
	const SETTINGS: String = "user://test_preferences.cfg"
	Preferences.open_settings(SETTINGS)
	_press(menu, "%Options")
	var panel: Node = menu.get_node("%SettingsPanel")
	var tabs: TabBar = panel.get_node("Tabs")
	tabs.current_tab = 1
	_check(panel.get_node("FlightControls").visible and not panel.get_node("ShowHud").visible, "主畫面設定可查看飛行操作")
	tabs.current_tab = 0
	(panel.get_node("Volume") as HSlider).value = 0
	_check(AudioServer.is_bus_mute(0), "主音量歸零時靜音")
	(panel.get_node("Volume") as HSlider).value = 45
	(panel.get_node("Sensitivity") as HSlider).value = 150
	(panel.get_node("ShowHud") as CheckButton).button_pressed = false
	(panel.get_node("Fullscreen") as CheckButton).button_pressed = true
	Preferences.open_settings("")
	Preferences.open_settings(SETTINGS)
	_check(Preferences.volume == 45 and not AudioServer.is_bus_mute(0) and Preferences.sensitivity == 150, "重讀音量與靈敏度")
	_check(not Preferences.hud and Preferences.fullscreen, "重讀飛行資訊與全螢幕設定")
	(menu.get_node("%PreferencesDialog") as AcceptDialog).hide()
	Preferences.open_settings("")
	DirAccess.remove_absolute(SETTINGS)
	_press(menu, "%OpenTasks")
	var field: LineEdit = menu.get_node("%TitleInput") as LineEdit
	var items: ItemList = menu.get_node("%TaskList") as ItemList
	var picker: OptionButton = menu.get_node("%TaskSize") as OptionButton
	_check(items.item_count == 3 and field.text.is_empty(), "自動加入三項初始任務，輸入欄留空")
	for i: int in range(3):
		var task: Dictionary = GameState.tasks[i]
		_check(task.daily and task.title == GameState.rules.task_templates[picker.get_item_metadata(i)] and task.size == picker.get_item_metadata(i), "各大小對應一個每日範本")
	GameState.open_save(TEST_SAVE)
	GameState.ensure_starter_tasks()
	_check(items.item_count == 3 and GameState.total_fuel == 0, "重開不重複加入或發放燃料")
	items.select(1)
	items.item_selected.emit(1)
	_press(menu, "%EditTask")
	var editor: ConfirmationDialog = menu.get_node("%EditDialog") as ConfirmationDialog
	var name_field: LineEdit = menu.get_node("%EditTitle") as LineEdit
	_check(name_field.text == "閱讀 30 分鐘" and (menu.get_node("%EditDaily") as CheckBox).button_pressed, "修改時帶入範本")
	name_field.text = "練習畫畫"
	(menu.get_node("%EditSize") as OptionButton).select(2)
	editor.get_ok_button().pressed.emit()
	GameState.open_save(TEST_SAVE)
	_check(items.item_count == 3 and items.get_item_text(1) == "每日　大型　練習畫畫", "修改後存檔且不新增任務")
	_check(GameState.finish_task(1) == 50 and GameState.edit_task(1, "畫畫", "small", true), "修改後按新大小領獎")
	_check(GameState.finish_task(1) < 0 and GameState.total_fuel == 50, "已完成任務修改後不重領")
	_check(not GameState.edit_task(1, "  ", "small", false), "拒絕空白修改")
	_check(GameState.edit_task(2, "單次", "large", false), "每日任務可改為單次")
	GameState.set_task_deleted(0, true)
	_check(_text(menu, "%TaskProgress").contains("50%"), "刪除後更新達成率")
	_check(_text(menu, "%ShieldProgress").contains("2 層"), "刪除後同步更新護盾")
	GameState.today_source = func() -> String: return "2027-01-01"
	GameState.open_save(TEST_SAVE)
	GameState.ensure_starter_tasks()
	_check(items.item_count == 1 and items.get_item_text(0) == "每日　小型　畫畫", "換日沿用修改且不補回已刪除或單次項目")
	_remove_test_save()
	GameState.today_source = func() -> String: return "2026-12-31"
	GameState.open_save(TEST_SAVE)
	field.text = "   "
	field.text_submitted.emit(field.text)
	_check(items.item_count == 0, "拒絕空白名稱")
	_check(_text(menu, "%TaskProgress") == "今日尚無任務", "空清單不顯示百分比")
	field.text = "  散步  "
	field.text_changed.emit(field.text)
	picker.select(1)
	picker.item_selected.emit(1)
	_check(field.text == "  散步  ", "切換大小保留自訂名稱")
	_press(menu, "%AddTask")
	_check(items.item_count == 1 and GameState.total_fuel == 0, "新增任務不發燃料")
	GameState.open_save(TEST_SAVE)
	_check(items.item_count == 1 and items.get_item_text(0) == "中型　散步", "重讀任務名稱和大小")
	items.select(0)
	items.item_selected.emit(0)
	_check(not (menu.get_node("%FinishTask") as Button).disabled, "選取後可完成")
	_press(menu, "%FinishTask")
	_press(menu, "%FinishTask")
	_check(GameState.total_fuel == 25 and items.get_item_text(0).begins_with("已完成"), "連按只領一次")
	_check(_text(menu, "%AiSubtitle").contains("25 燃料"), "任務播報實際燃料")
	GameState.open_save(TEST_SAVE)
	_check(GameState.finish_task(0) < 0, "讀檔後不能重領")
	var trash: Button = menu.get_node("%ShowDeleted") as Button
	items.select(0)
	items.item_selected.emit(0)
	_check((menu.get_node("%FinishTask") as Button).disabled, "可選取已完成任務但不能再完成")
	_press(menu, "%ChangeDeleted")
	GameState.open_save(TEST_SAVE)
	_check(items.item_count == 0 and GameState.total_fuel == 25, "刪除後讀檔保留燃料")
	trash.button_pressed = true
	_check(items.item_count == 1, "已刪除清單保留任務")
	items.select(0)
	items.item_selected.emit(0)
	_press(menu, "%ChangeDeleted")
	trash.button_pressed = false
	GameState.open_save(TEST_SAVE)
	_check(items.item_count == 1 and GameState.finish_task(0) < 0 and GameState.total_fuel == 25, "復原後讀檔不可重領")
	GameState.add_task("整理書桌", "small")
	GameState.set_task_deleted(1, true)
	_check(GameState.finish_task(1) < 0, "不能完成已刪除的任務")
	GameState.set_task_deleted(1, false)
	GameState.finish_task(1)
	_check(_text(menu, "%FuelValue") == "35", "完成小型與中型任務後累計 35")
	_check(_text(menu, "%DistanceValue") == "350 公里", "距離為 350 公里")
	_check(_text(menu, "%WaypointValue") == "月球，還差 265 燃料", "下一航點為月球")
	(menu.get_node("%Tasks") as AcceptDialog).hide()
	_press(menu, "%OpenMap")
	await get_tree().process_frame
	await get_tree().process_frame
	var map: AcceptDialog = menu.get_node("%StarMap") as AcceptDialog
	_check(map.size.y <= get_viewport().get_visible_rect().size.y, "地圖高度未超出畫面")
	var stops: HBoxContainer = map.get_node("%Stops") as HBoxContainer
	_check(map.visible and stops.get_child_count() == 7 and _text(map, "%Route").contains("265 燃料"), "星域地圖同步航程")
	var planets: SubViewport = map.get_node("%Planets") as SubViewport
	var bodies: Array = planets.get("bodies")
	_check(bodies.size() == stops.get_child_count() and planets.is_processing(), "每個航點都有立體星球")
	var initial_basis: Basis = bodies[0].basis
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not initial_basis.is_equal_approx(bodies[0].basis) and map.get("ship_position") > 0.0, "地圖開啟時星球自轉與星艦移動")
	if "--capture-map" in OS.get_cmdline_user_args():
		await get_tree().create_timer(1.3).timeout
		await RenderingServer.frame_post_draw
		var screenshot: Image = get_viewport().get_texture().get_image()
		_check(screenshot.save_png("res://../map_preview.png") == OK, "輸出星域地圖預覽")
	(stops.get_child(6) as Button).pressed.emit()
	_check(_text(map, "%Detail").contains("9965 燃料") and GameState.total_fuel == 35, "預覽海王星不扣燃料")
	(stops.get_child(0) as Button).pressed.emit()
	_check(_text(map, "%Detail").contains("已抵達"), "地球顯示已抵達")
	map.hide()
	_check(not planets.is_processing() and planets.render_target_update_mode == SubViewport.UPDATE_DISABLED, "關閉地圖停止渲染")
	_press(menu, "%OpenTasks")
	for index: int in range(2, 5):
		GameState.add_task("閱讀", "large")
		items.select(index)
		items.item_selected.emit(index)
		_press(menu, "%FinishTask")
		if index == 3:
			_check(_text(menu, "%AiSubtitle").contains("充能完畢"), "充滿時播報")
	_check(_text(menu, "%AiSubtitle").contains("已達上限"), "達上限後仍播報完成")
	GameState.open_save(TEST_SAVE)
	_check(GameState.total_fuel == 100 and items.get_item_text(4).begins_with("已完成"), "達上限仍儲存完成狀態")
	_check(_text(menu, "%TaskProgress") == "今日達成率　100%　（5 / 5 項）", "燃料滿額後仍計入達成率")
	_check(_text(menu, "%ShieldProgress").contains("3 層"), "讀檔後顯示三層護盾")
	(menu.get_node("%Tasks") as AcceptDialog).hide()
	_check(_text(menu, "%TodayValue") == "100 / 100 燃料", "每日上限為 100")
	_check(is_equal_approx((menu.get_node("%TodayBar") as ProgressBar).value, 100.0), "進度條滿格")
	var event_button: Button = menu.get_node("%DailyEvent") as Button
	var event_dialog: AcceptDialog = menu.get_node("%EventDialog") as AcceptDialog
	_check(not event_button.disabled, "滿額可查看白天事件")
	_press(menu, "%DailyEvent")
	_check(event_dialog.title == "微隕石雨" and event_dialog.dialog_text.contains("毫髮無傷"), "白天事件採用三層護盾結果")
	_check(event_dialog.dialog_text.contains("偵測到微隕石雨"), "白天事件字幕")
	event_dialog.hide()
	GameState.open_save(TEST_SAVE)
	_check(event_button.disabled and GameState.trigger_daily_event("day").is_empty(), "讀檔後白天事件不能重複")
	GameState.hour_source = func() -> int: return 18
	GameState.check_date()
	_check(not event_button.disabled, "夜晚保留當日充能")
	_press(menu, "%DailyEvent")
	_check(event_dialog.title == "極光共振" and event_button.disabled, "夜晚事件只能觸發一次")
	_check(_text(menu, "%AiSubtitle").contains("極光共振"), "夜晚事件播報")
	event_dialog.hide()
	_press(menu, "%NewDay")
	_check(_text(menu, "%TodayValue") == "0 / 100 燃料" and _text(menu, "%FuelValue") == "100", "換日只重置今日量")
	_check((menu.get_node("%Launch") as Button).pressed.get_connections().size() == 1, "飛行測試按鈕已連接")
	_check((menu.get_node("%Prologue") as Button).pressed.get_connections().size() == 1, "序章按鈕已連接")
	_check(_text(menu, "%SaveStatus") == "進度已儲存", "顯示儲存狀態")
	_press(menu, "%OpenTasks")
	var daily: CheckBox = menu.get_node("%RepeatDaily") as CheckBox
	daily.button_pressed = true
	field.text = "閱讀每日報告"
	field.text_submitted.emit(field.text)
	var original: int = GameState.tasks.size() - 1
	_check(not daily.button_pressed and GameState.finish_task(original) == 25, "每日任務首日完成")
	GameState.add_task("已取消", "small", true)
	GameState.set_task_deleted(original + 1, true)
	GameState.today_source = func() -> String: return "2027-01-01"
	GameState.check_date()
	GameState.check_date()
	_check(GameState.seen_events.is_empty() and event_button.disabled, "換日清空事件和充能")
	_check(items.item_count == 1 and items.get_item_text(0) == "每日　中型　閱讀每日報告", "跨年只建立一次有效每日任務")
	_check(GameState.counted_today == 0 and GameState.total_fuel == 125, "換日不自動領獎")
	var next: int = GameState.tasks.size() - 1
	_check(GameState.finish_task(next) == 25 and GameState.tasks[original].completed, "新一天可領獎，前日紀錄保留")
	GameState.open_save(TEST_SAVE)
	_check(items.item_count == 1 and GameState.finish_task(next) < 0, "同日讀檔不可重領每日任務")
	GameState.today_source = func() -> String: return "2027-01-05"
	GameState.open_save(TEST_SAVE)
	_check(items.item_count == 1 and GameState.tasks.size() == next + 2, "離線多天只建立今天的任務")
	_check(GameState.finish_task(next + 1) == 25 and GameState.total_fuel == 175, "離線後仍可完成每日任務")
	_remove_test_save()
	# 讓音訊執行緒在測試結束前釋放最後一段播報。
	menu.free()
	await get_tree().create_timer(0.35).timeout
	print("PASS" if failures == 0 else "FAILED: %d" % failures)
	get_tree().quit(failures)


func _remove_test_save() -> void:
	for path: String in [TEST_SAVE, "user://test_menu.backup.json", "user://test_menu.tmp.json"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _press(menu: Control, path: String) -> void:
	(menu.get_node(path) as Button).pressed.emit()


func _text(menu: Node, path: String) -> String:
	return (menu.get_node(path) as Label).text


func _check(condition: bool, label: String) -> void:
	print(("ok   " if condition else "FAIL ") + label)
	if not condition:
		failures += 1
