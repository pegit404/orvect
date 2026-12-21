extends Node
## 全域遊戲狀態（自動載入，名稱 GameState）。
## 目前包含航行進度、序章修復進度、本機存檔與換日，還沒有帳號與雲端同步。
## 每次進度改變都會立即存檔到 user://save.json。

signal voyage_changed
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
var save_message: String = ""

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
	repaired_parts.clear()
	var content: Dictionary = _store.read()
	if not content.is_empty():
		var voyage: Dictionary = content["voyage"]
		total_fuel = int(voyage["total_fuel"])
		counted_today = int(voyage["counted_today"])
		progress_date = str(voyage["progress_date"])
		# 舊存檔沒有序章欄位，視為尚未修復任何部位。
		if content.has("prologue"):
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
	repaired_parts.append(part_id)
	_save()
	prologue_changed.emit()
	return true


## 完成一個任務。回傳這次實際計入距離的燃料。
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
	_save()
	voyage_changed.emit()


## 日期往後才換日。電腦時間被調回過去時不歸零，避免重複取得當日燃料。
func check_date() -> void:
	var today: String = _today()
	if today > progress_date:
		progress_date = today
		counted_today = 0
		voyage_changed.emit()


func _save() -> void:
	var saved: bool = _store.write({
		"voyage": {
			"total_fuel": total_fuel,
			"counted_today": counted_today,
			"progress_date": progress_date,
		},
		"prologue": {
			"repaired": repaired_parts.duplicate(),
		},
	})
	if saved:
		_set_message("進度已儲存")
	elif _store.status != SaveStore.Status.BLOCKED:
		_set_message("儲存失敗，請檢查磁碟空間")


func _is_valid(content: Dictionary) -> bool:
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
