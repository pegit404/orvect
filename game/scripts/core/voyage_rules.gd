extends RefCounted
## 航行規則：任務燃料、每日距離上限、航行距離、航點與自律護盾。
## 所有數值都從 res://data/voyage_rules.json 讀取，這裡只放計算方式。

const RULES_PATH := "res://data/voyage_rules.json"

var fuel_by_size: Dictionary = {}
var daily_distance_cap: int = 0
var km_per_fuel: int = 0
var launch_fuel_cost: int = 0
var waypoints: Array = []
var shield_thresholds: Array = []


func _init(path: String = RULES_PATH) -> void:
	var text := FileAccess.get_file_as_string(path)
	var data: Variant = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		push_error("無法讀取航行規則：%s" % path)
		return
	fuel_by_size = data["fuel_by_task_size"]
	daily_distance_cap = int(data["daily_distance_fuel_cap"])
	km_per_fuel = int(data["km_per_fuel"])
	launch_fuel_cost = int(data["launch_fuel_cost"])
	waypoints = data["waypoints"]
	shield_thresholds = data["shield_thresholds"]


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


## 依近七日任務達成率（0.0～1.0）回傳自律護盾層數。
func shield_layers(completion_rate: float) -> int:
	for threshold: Dictionary in shield_thresholds:
		if completion_rate >= float(threshold["min_rate"]):
			return int(threshold["layers"])
	return 1
