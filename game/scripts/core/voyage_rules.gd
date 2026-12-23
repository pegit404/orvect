extends RefCounted
## 航行規則：任務燃料、每日距離上限、航行距離、航點與自律護盾。
## 所有數值都從 res://data/voyage_rules.json 讀取，這裡只放計算方式。

const RULES_PATH := "res://data/voyage_rules.json"

var fuel_by_size: Dictionary = {}
var task_templates: Dictionary = {}
var daily_distance_cap: int = 0
var km_per_fuel: int = 0
var launch_fuel_cost: int = 0
var waypoints: Array = []
var shield_thresholds: Array = []
var shield_days: int
var daily_events: Dictionary
var ai_messages: Dictionary
var shield_penalty: int
const SECONDS_PER_DAY: int = 86400


func _init(path: String = RULES_PATH) -> void:
	var text := FileAccess.get_file_as_string(path)
	var data: Variant = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		push_error("無法讀取航行規則：%s" % path)
		return
	fuel_by_size = data["fuel_by_task_size"]
	task_templates = data.get("task_templates", {})
	daily_distance_cap = int(data["daily_distance_fuel_cap"])
	km_per_fuel = int(data["km_per_fuel"])
	launch_fuel_cost = int(data["launch_fuel_cost"])
	waypoints = data["waypoints"]
	shield_thresholds = data["shield_thresholds"]
	shield_days = int(data["shield_days"])
	daily_events = data["daily_events"]
	ai_messages = data["ai_messages"]
	shield_penalty = int(data["shield_penalty_per_condition"])


func task_announcement(added: int, counted: int) -> String:
	if added <= 0:
		return ai_messages.capped
	if counted >= daily_distance_cap:
		return ai_messages.full
	return ai_messages.task % added


func event_period(hour: int) -> String:
	return "day" if hour >= daily_events.day_start and hour < daily_events.night_start else "night"


func event_ready(counted: int, period: String, seen: Dictionary) -> bool:
	return counted >= daily_distance_cap and not seen.has(period)


## 暫定：各大小等權，已刪除的任務不列入統計。
func task_progress(tasks: Array, date: String) -> Dictionary:
	return _progress_between(tasks, date, date)


## 暫定：含今天，以期間內完成總數除以任務總數。沒有任務時採最低護盾。
func shield_progress(tasks: Array, today: String, damaged: bool = false, negative: bool = false) -> Dictionary:
	var end: int = Time.get_unix_time_from_datetime_string(today + "T00:00:00")
	var first: String = Time.get_date_string_from_unix_time(end - (shield_days - 1) * SECONDS_PER_DAY)
	var result: Dictionary = _progress_between(tasks, first, today)
	var penalty: int = (int(damaged) + int(negative)) * shield_penalty
	result["layers"] = maxi(shield_layers(0.0), shield_layers(result.rate) - penalty)
	return result


func _progress_between(tasks: Array, first: String, last: String) -> Dictionary:
	var total: int = 0
	var completed: int = 0
	for task: Dictionary in tasks:
		if task.date < first or task.date > last or task.get("deleted", false):
			continue
		total += 1
		if task.get("completed", false):
			completed += 1
	var rate: float = float(completed) / total if total > 0 else 0.0
	return {"completed": completed, "total": total, "rate": rate}


## 暫定：只建立今天的任務，不補建離線日。前次刪除且未復原的任務停止重複。
static func daily_tasks(tasks: Array, previous: String, today: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if today <= previous:
		return result
	for task: Dictionary in tasks:
		if task.date != previous or not task.get("daily", false) or task.get("deleted", false):
			continue
		result.append({"title": task.title, "size": task.size, "date": today, "daily": true})
	return result


## 完成一個任務時，實際計入航行距離的燃料。
## counted_today：今天已經計入的燃料。超過每日上限的部分不計入距離，但任務仍算完成。
func counted_fuel(task_size: String, counted_today: int) -> int:
	var fuel: int = int(fuel_by_size.get(task_size, 0))
	var room: int = maxi(daily_distance_cap - counted_today, 0)
	return mini(fuel, room)


## 累計燃料換算成虛擬航行距離（公里）。
func distance_km(total_fuel: int) -> int:
	return total_fuel * km_per_fuel


## 下一個尚未抵達的航點；全部抵達時回傳空字典。
func next_waypoint(total_fuel: int) -> Dictionary:
	for waypoint: Dictionary in waypoints:
		if int(waypoint["fuel"]) > total_fuel:
			return waypoint
	return {}


## 已經抵達的航點清單（包含起點地球）。
func reached_waypoints(total_fuel: int) -> Array:
	var reached: Array = []
	for waypoint: Dictionary in waypoints:
		if int(waypoint["fuel"]) <= total_fuel:
			reached.append(waypoint)
	return reached


## 第一幕航點依累計燃料遞增。位置為航段序號加上該段已完成比例。
func route_progress(total_fuel: int) -> Dictionary:
	var reached: int = reached_waypoints(total_fuel).size()
	var last: int = maxi(0, reached - 1)
	var position: float = float(last)
	var remaining: int = 0
	if reached < waypoints.size():
		var start: int = int(waypoints[last].fuel)
		var target: int = int(waypoints[reached].fuel)
		remaining = target - total_fuel
		position += clampf(inverse_lerp(float(start), float(target), float(total_fuel)), 0.0, 1.0)
	return {"reached": reached, "position": position, "remaining": remaining}


## 依近七日任務達成率（0.0～1.0）回傳自律護盾層數。
func shield_layers(completion_rate: float) -> int:
	for threshold: Dictionary in shield_thresholds:
		if completion_rate >= float(threshold["min_rate"]):
			return int(threshold["layers"])
	return int(shield_thresholds.back()["layers"])
