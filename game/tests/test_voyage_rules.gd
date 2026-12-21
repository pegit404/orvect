extends SceneTree
## 航行規則測試。在 game 資料夾外執行：
## godot --headless --path game --script res://tests/test_voyage_rules.gd
## 全部通過時結束代碼為 0，否則為失敗數量。

const VoyageRules := preload("res://scripts/core/voyage_rules.gd")


func _init() -> void:
	var rules := VoyageRules.new()
	var failures := 0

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
