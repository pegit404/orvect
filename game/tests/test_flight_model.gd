extends SceneTree
## 飛行手感計算測試。在儲存庫根目錄執行：
## godot --headless --path game --script res://tests/test_flight_model.gd

const FlightModel := preload("res://scripts/core/flight_model.gd")

const ASSIST := 0
const MANUAL := 2


func _init() -> void:
	var model := FlightModel.new()
	var failures := 0
	var forward := Vector3(0.0, 0.0, -1.0)

	var moving: Vector3 = model.step_local_velocity(Vector3.ZERO, forward, ASSIST, false, 0.1)
	failures += _check(moving.z < 0.0, "按前進會往 -Z（前方）加速")

	var coasting: Vector3 = model.step_local_velocity(Vector3(0.0, 0.0, -20.0), Vector3.ZERO, MANUAL, false, 1.0)
	failures += _check(is_equal_approx(coasting.z, -20.0), "全手動放開按鍵後速度保留")

	var slowing: Vector3 = model.step_local_velocity(Vector3(0.0, 0.0, -20.0), Vector3.ZERO, ASSIST, false, 1.0)
	failures += _check(absf(slowing.z) < 20.0, "輔助模式放開按鍵後會減速")

	var side: Vector3 = model.step_local_velocity(Vector3(10.0, 0.0, -10.0), forward, ASSIST, false, 1.0)
	failures += _check(absf(side.x) < 10.0, "輔助模式會修正側滑")

	var capped := Vector3.ZERO
	for i: int in 200:
		capped = model.step_local_velocity(capped, forward, ASSIST, false, 0.1)
	failures += _check(capped.length() <= model.max_speed + 0.01, "一般速度不超過上限")

	var boosted := capped
	for i: int in 200:
		boosted = model.step_local_velocity(boosted, forward, ASSIST, true, 0.1)
	failures += _check(boosted.length() > model.max_speed, "衝刺可以超過一般上限")

	var after_boost: Vector3 = model.step_local_velocity(boosted, forward, ASSIST, false, 0.1)
	failures += _check(after_boost.length() > model.max_speed, "放開衝刺後速度逐漸降回，不會瞬間停住")

	print("飛行手感測試：%d 項失敗" % failures)
	quit(failures)


func _check(passed: bool, label: String) -> int:
	print(("通過  " if passed else "失敗  ") + label)
	return 0 if passed else 1
