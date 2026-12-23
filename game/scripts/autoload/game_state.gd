extends Node
## 全域遊戲狀態（自動載入，名稱 GameState）。
## 目前包含航行進度、序章修復進度、本機存檔與換日，還沒有帳號與雲端同步。
## 每次進度改變都會立即存檔到 user://save.json。

signal voyage_changed
signal period_changed
var hour_source: Callable = func() -> int: return Time.get_time_dict_from_system().hour
var current_period: String = ""
var seen_events: Dictionary = {}
## 序章修復進度改變。
signal prologue_changed
## 存檔狀態改變，文字可直接顯示給玩家。
signal save_status_changed(message: String)

const VoyageRules := preload("res://scripts/core/voyage_rules.gd")
const SaveStore := preload("res://scripts/core/save_store.gd")
const PrologueRules := preload("res://scripts/core/prologue_rules.gd")

const SAVE_PATH: String = "user://save.json"
const DATE_CHECK_SECONDS: float = 20.0

var rules: VoyageRules = VoyageRules.new()
var prologue_rules: PrologueRules = PrologueRules.new()

## 正式航行累計燃料（不含啟航消耗）。
var total_fuel: int = 0
## 今天已經計入距離的燃料。
var counted_today: int = 0
## counted_today 屬於哪一天（YYYY-MM-DD，電腦當地日期）。
var progress_date: String = ""
## 序章已修復的部位 id（依修復順序）。
var repaired_parts: Array[String] = []
## 目前持有的通用維修材料。完成今日任務依大小取得（數值暫定，見 data/prologue.json）。
var repair_materials: int = 0
## 今天已取得的維修材料，用來計算每日上限。
var materials_today: int = 0
var save_message: String = ""
## 每筆任務保留建立日期，舊存檔預設為空清單。此單例不需預設子節點。
var tasks: Array = []
var _starter_tasks_added: bool = false

## 取得今天日期的函式；測試時可替換。換日以當地午夜為準（暫定）。
var today_source: Callable = func() -> String: return Time.get_date_string_from_system()

var _store: SaveStore


func _ready() -> void:
	open_save(SAVE_PATH)
	var timer: Timer = Timer.new()
	timer.wait_time = DATE_CHECK_SECONDS
	timer.autostart = true
	timer.timeout.connect(check_date)
	add_child(timer)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and _store != null:
		check_date()


## 從指定位置讀取進度。只讀取，不會寫入。
func open_save(path: String) -> void:
	_store = SaveStore.new(path, _is_valid)
	total_fuel = 0
	counted_today = 0
	progress_date = _today()
	tasks = []
	repaired_parts.clear()
	repair_materials = 0
	materials_today = 0
	var content: Dictionary = _store.read()
	seen_events = content.get("seen_events", {})
	_starter_tasks_added = content.get("starter_tasks_added", false)
	if not content.is_empty():
		tasks = content.get("tasks", [])
		var voyage: Dictionary = content["voyage"]
		total_fuel = int(voyage["total_fuel"])
		counted_today = int(voyage["counted_today"])
		progress_date = str(voyage["progress_date"])
		# 舊存檔沒有序章欄位，視為尚未修復任何部位。
		if content.has("prologue"):
			repair_materials = int((content["prologue"] as Dictionary).get("materials", 0))
			materials_today = int((content["prologue"] as Dictionary).get("materials_today", 0))
			for part_id: Variant in (content["prologue"] as Dictionary)["repaired"]:
				repaired_parts.append(str(part_id))
	match _store.status:
		SaveStore.Status.EMPTY:
			_set_message("進度會自動儲存")
		SaveStore.Status.LOADED:
			_set_message("已讀取上次進度")
		SaveStore.Status.RECOVERED:
			_set_message("存檔異常，已從備份復原")
		SaveStore.Status.LOST:
			_set_message("存檔損壞，已重新開始；原檔已保留")
		SaveStore.Status.BLOCKED:
			_set_message("無法使用現有存檔，本次進度不會儲存")
	check_date()
	voyage_changed.emit()
	prologue_changed.emit()


## AI 核心是否已喚醒。
func is_ai_awake() -> bool:
	return prologue_rules.is_awake(repaired_parts)


## 修復序章的一個部位。不符合規則（例如 AI 核心還沒喚醒）時回傳 false，不會存檔。
func repair_part(part_id: String) -> bool:
	if not prologue_rules.can_repair(part_id, repaired_parts):
		return false
	var cost: int = prologue_rules.material_cost(part_id)
	if repair_materials < cost:
		return false
	repair_materials -= cost
	repaired_parts.append(part_id)
	_save()
	prologue_changed.emit()
	return true


## 首次進入主畫面時一次加入，之後刪除不會再補回。
func ensure_starter_tasks() -> void:
	check_date()
	if _starter_tasks_added:
		return
	for key: String in rules.task_templates:
		var title: String = rules.task_templates[key]
		var exists: bool = false
		for task: Dictionary in tasks:
			if task.date == progress_date and task.size == key and task.title == title and task.get("daily", false):
				exists = true
				break
		if not exists:
			tasks.append({"title": title, "size": key, "date": progress_date, "daily": true})
	_starter_tasks_added = true
	_save()
	voyage_changed.emit()


func add_task(title: String, task_size: String, daily: bool = false) -> bool:
	var clean_title: String = title.strip_edges()
	if clean_title.is_empty() or not rules.fuel_by_size.has(task_size):
		return false
	check_date()
	tasks.append({"title": clean_title, "size": task_size, "date": progress_date, "daily": daily})
	_save()
	voyage_changed.emit()
	return true


## 原地更新今日任務，保留完成紀錄與已發放的燃料。
func edit_task(index: int, title: String, task_size: String, daily: bool) -> bool:
	check_date()
	var clean_title: String = title.strip_edges()
	if index < 0 or index >= tasks.size() or clean_title.is_empty() or not rules.fuel_by_size.has(task_size):
		return false
	var task: Dictionary = tasks[index]
	if task.date != progress_date or task.get("deleted", false):
		return false
	task.title = clean_title
	task["size"] = task_size
	task.daily = daily
	_save()
	voyage_changed.emit()
	return true


## 刪除只改變顯示狀態，保留原任務與領獎紀錄。
func set_task_deleted(index: int, deleted: bool) -> bool:
	check_date()
	if index < 0 or index >= tasks.size():
		return false
	var task: Dictionary = tasks[index]
	if task.date != progress_date or task.get("deleted", false) == deleted:
		return false
	task["deleted"] = deleted
	_save()
	voyage_changed.emit()
	return true


## 清單每筆對應一天。完成狀態與燃料一起存檔，達上限也記錄完成。
func finish_task(index: int) -> int:
	check_date()
	if index < 0 or index >= tasks.size():
		return -1
	var task: Dictionary = tasks[index]
	if task.date != progress_date or task.get("completed", false) or task.get("deleted", false):
		return -1
	task["completed"] = true
	var materials: int = prologue_rules.earned_materials(task.size, materials_today)
	repair_materials += materials
	materials_today += materials
	# complete_task 會存檔，材料和完成狀態一起寫入。
	var added: int = complete_task(task.size)
	prologue_changed.emit()
	return added


## 計入燃料。清單操作一律先經過 finish_task。
func complete_task(task_size: String) -> int:
	check_date()
	var added: int = rules.counted_fuel(task_size, counted_today)
	counted_today += added
	total_fuel += added
	_save()
	voyage_changed.emit()
	return added


## 進入新的一天：今日計入的燃料歸零。目前只給開發測試使用，正常換日由 check_date 處理。
func start_new_day() -> void:
	counted_today = 0
	materials_today = 0
	_save()
	voyage_changed.emit()
	prologue_changed.emit()


## 日期往後才換日。電腦時間被調回過去時不歸零，避免重複取得當日燃料。
func check_date() -> void:
	var today: String = _today()
	var period: String = rules.event_period(hour_source.call())
	var changed: bool = current_period != period
	current_period = period
	if today > progress_date:
		seen_events = {}
		tasks.append_array(VoyageRules.daily_tasks(tasks, progress_date, today))
		progress_date = today
		counted_today = 0
		materials_today = 0
		voyage_changed.emit()
		prologue_changed.emit()
	if changed:
		period_changed.emit()


func trigger_daily_event(expected_period: String) -> Dictionary:
	check_date()
	if current_period != expected_period or _today() != progress_date:
		return {}
	if not rules.event_ready(counted_today, current_period, seen_events):
		return {}
	var shield: Dictionary = rules.shield_progress(tasks, progress_date)
	var event: Dictionary = rules.daily_events[current_period]
	var outcome: String = event.get("outro", "")
	if event.has("results"):
		outcome = event.results[str(shield.layers)]
	seen_events[current_period] = true
	_save()
	voyage_changed.emit()
	return {"title": event.title, "text": "%s\n\n自律護盾 %d 層\n%s" % [event.intro, shield.layers, outcome]}


func _save() -> void:
	var saved: bool = _store.write({
		"seen_events": seen_events,
		"starter_tasks_added": _starter_tasks_added,
		"tasks": tasks,
		"voyage": {
			"total_fuel": total_fuel,
			"counted_today": counted_today,
			"progress_date": progress_date,
		},
		"prologue": {
			"repaired": repaired_parts.duplicate(),
			"materials": repair_materials,
			"materials_today": materials_today,
		},
	})
	if saved:
		_set_message("進度已儲存")
	elif _store.status != SaveStore.Status.BLOCKED:
		_set_message("儲存失敗，請檢查磁碟空間")


func _is_valid(content: Dictionary) -> bool:
	if typeof(content.get("seen_events", {})) != TYPE_DICTIONARY:
		return false
	for key: String in content.get("seen_events", {}):
		if key not in ["day", "night"] or typeof(content.seen_events[key]) != TYPE_BOOL or not content.seen_events[key]:
			return false
	if typeof(content.get("starter_tasks_added", false)) != TYPE_BOOL:
		return false
	if typeof(content.get("tasks", [])) != TYPE_ARRAY:
		return false
	for task: Variant in content.get("tasks", []):
		if not task is Dictionary or not task.get("title") is String or task.title.strip_edges().is_empty():
			return false
		if not task.get("size") is String or not rules.fuel_by_size.has(task.size):
			return false
		if not task.get("date") is String or not _is_date(task.date):
			return false
		if typeof(task.get("completed", false)) != TYPE_BOOL:
			return false
		if typeof(task.get("deleted", false)) != TYPE_BOOL:
			return false
		if typeof(task.get("daily", false)) != TYPE_BOOL:
			return false
	if typeof(content.get("voyage")) != TYPE_DICTIONARY:
		return false
	var voyage: Dictionary = content["voyage"]
	if not _is_count(voyage.get("total_fuel")) or not _is_count(voyage.get("counted_today")):
		return false
	var date: Variant = voyage.get("progress_date")
	if typeof(date) != TYPE_STRING or not _is_date(date):
		return false
	if content.has("prologue"):
		var prologue: Variant = content["prologue"]
		if typeof(prologue) != TYPE_DICTIONARY or typeof((prologue as Dictionary).get("repaired")) != TYPE_ARRAY:
			return false
		if not _is_count((prologue as Dictionary).get("materials", 0.0)):
			return false
		var earned: Variant = (prologue as Dictionary).get("materials_today", 0.0)
		if not _is_count(earned) or float(earned) > float(prologue_rules.daily_material_cap):
			return false
		if not prologue_rules.is_valid_record((prologue as Dictionary)["repaired"]):
			return false
	return float(voyage["counted_today"]) <= minf(rules.daily_distance_cap, float(voyage["total_fuel"]))


## JSON 的數字一律讀成浮點數，這裡確認它是合理的非負整數。
func _is_count(value: Variant) -> bool:
	return typeof(value) == TYPE_FLOAT and float(value) >= 0.0 and float(value) <= 1.0e9 \
		and float(value) == floorf(float(value))


func _is_date(text: String) -> bool:
	var pattern: RegEx = RegEx.create_from_string("^\\d{4}-(0[1-9]|1[0-2])-(0[1-9]|[12]\\d|3[01])$")
	return pattern.search(text) != null


func _today() -> String:
	return str(today_source.call())


func _set_message(message: String) -> void:
	save_message = message
	save_status_changed.emit(message)
