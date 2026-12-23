extends SceneTree
## 航行規則測試。在 game 資料夾外執行：
## godot --headless --path game --script res://tests/test_voyage_rules.gd
## 全部通過時結束代碼為 0，否則為失敗數量。

const VoyageRules := preload("res://scripts/core/voyage_rules.gd")


func _init() -> void:
	var rules := VoyageRules.new()
	var failures: int = 0
	var midway: Dictionary = rules.route_progress(150)
	failures += _check(is_equal_approx(midway.position, 0.5) and midway.remaining == 150, "航段中途位置")
	var lunar: Dictionary = rules.route_progress(300)
	failures += _check(lunar.reached == 2 and lunar.remaining == 900 and lunar.position == 1.0, "抵達月球切換火星航段")
	var end: Dictionary = rules.route_progress(10500)
	failures += _check(end.reached == 7 and end.position == 6.0 and end.remaining == 0, "超過終點仍停在海王星")
	failures += _check(rules.task_announcement(15, 100) == rules.ai_messages.full, "首次充滿播報事件")
	failures += _check(rules.task_announcement(0, 100) == rules.ai_messages.capped, "滿額後不重播充能")
	failures += _check(rules.event_period(5) == "night" and rules.event_period(6) == "day", "六點切換白天")
	failures += _check(rules.event_period(17) == "day" and rules.event_period(18) == "night", "十八點切換夜晚")
	failures += _check(not rules.event_ready(99, "day", {}), "未滿額不能觸發")
	failures += _check(rules.event_ready(100, "night", {"day": true}), "日夜各可觸發一次")
	var history: Array = [
		{"date": "2026-12-25", "completed": true},
		{"date": "2026-12-26", "completed": true},
		{"date": "2027-01-01"},
		{"date": "2027-01-01", "deleted": true},
		{"date": "2027-01-02", "completed": true},
	]
	var shield: Dictionary = rules.shield_progress(history, "2027-01-01")
	failures += _check(shield.total == 2 and shield.completed == 1 and shield.layers == 2, "跨年只計含今天七日，50% 兩層")
	for i: int in range(3):
		history.append({"date": "2027-01-01", "completed": true})
	failures += _check(rules.shield_progress(history, "2027-01-01").layers == 3, "跨月合計四項完成，80% 三層")
	failures += _check(rules.shield_progress(history, "2027-01-01", true).layers == 2, "損傷扣一層")
	failures += _check(rules.shield_progress(history, "2027-01-01", true, true).layers == 1, "兩種狀態各扣一層")
	failures += _check(rules.shield_progress([], "2027-01-01", true, true).layers == 1, "無任務且受損仍保留一層")
	var sample: Array = [
		{"date": "2026-12-31", "completed": true, "size": "small"},
		{"date": "2026-12-31", "size": "large"},
		{"date": "2026-12-31", "completed": true, "deleted": true},
		{"date": "2026-12-30", "completed": true},
	]
	var progress: Dictionary = rules.task_progress(sample, "2026-12-31")
	failures += _check(progress.total == 2 and progress.completed == 1 and is_equal_approx(progress.rate, 0.5), "達成率排除已刪除與其他日期")
	failures += _check(rules.task_progress([], "2026-12-31").total == 0, "空清單可統計")
	var old: Array = [{"date": "2026-12-31", "title": "散步", "size": "small", "daily": true}]
	var fresh: Array[Dictionary] = VoyageRules.daily_tasks(old, "2026-12-31", "2027-01-01")
	failures += _check(fresh.size() == 1 and fresh[0].date == "2027-01-01", "未完成的每日任務隔天繼續")
	failures += _check(VoyageRules.daily_tasks(old, "2026-12-31", "2026-12-30").is_empty(), "日期倒退不建立任務")

	failures += _check(rules.counted_fuel("small", 0) == 10, "小型任務 10 燃料")
	failures += _check(rules.counted_fuel("medium", 0) == 25, "中型任務 25 燃料")
	failures += _check(rules.counted_fuel("large", 0) == 50, "大型任務 50 燃料")
	failures += _check(rules.counted_fuel("large", 80) == 20, "超過每日 100 的部分不計入距離")
	failures += _check(rules.counted_fuel("small", 100) == 0, "達到每日上限後計入 0")
	failures += _check(rules.distance_km(300) == 3000, "1 燃料 = 10 公里")
	failures += _check(rules.next_waypoint(0)["id"] == "moon", "起點的下一航點是月球")
	failures += _check(rules.next_waypoint(300)["id"] == "mars", "抵達月球後下一航點是火星")
	failures += _check(rules.next_waypoint(10000).is_empty(), "抵達海王星後沒有下一航點")
	failures += _check(rules.reached_waypoints(1200).size() == 3, "1200 燃料已抵達地球、月球、火星")
	failures += _check(rules.shield_layers(0.8) == 3, "達成率 80% 為 3 層護盾")
	failures += _check(rules.shield_layers(0.5) == 2, "達成率 50% 為 2 層護盾")
	failures += _check(rules.shield_layers(0.2) == 1, "其餘為 1 層護盾")

	print("航行規則測試：%d 項失敗" % failures)
	quit(failures)


func _check(passed: bool, label: String) -> int:
	print(("通過  " if passed else "失敗  ") + label)
	return 0 if passed else 1
