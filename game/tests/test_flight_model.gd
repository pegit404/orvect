extends SceneTree
## 飛行手感計算測試。在儲存庫根目錄執行：
## godot --headless --path game --script res://tests/test_flight_model.gd

const RollController := preload("res://scripts/core/ship_roll_controller.gd")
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

	var roll: RollController = RollController.new()
	for i: int in 60:
		roll.step(Basis.IDENTITY, 1.0, model, 1.0 / 60.0)
	failures += _check(is_equal_approx(roll.speed, model.roll_speed), "持續滾轉達到設定上限")
	for i: int in 60:
		roll.step(Basis.IDENTITY, 0.0, model, 1.0 / 60.0)
	failures += _check(is_zero_approx(roll.speed), "放開翻滾後停止")
	for pitch: float in [0.0, PI * 0.5, -PI * 0.5, 0.72]:
		var heading: Basis = Basis(Vector3.RIGHT, pitch) * Basis(Vector3.FORWARD, 1.1)
		roll.angle = 1.8
		roll.level(Basis.IDENTITY)
		for i: int in 180:
			roll.step(heading, 0.0, model, 1.0 / 60.0)
		var result: Basis = heading * Basis(Vector3.FORWARD, roll.angle)
		var expected: Basis = Basis(Vector3.RIGHT, pitch)
		failures += _check(not roll.leveling and result.y.dot(expected.y) > 0.9999 and result.z.is_equal_approx(heading.z), "水平校準保留艦首方向 %f" % pitch)
	roll.angle = deg_to_rad(179.0)
	roll.step(Basis.IDENTITY, 0.0, model, 1.0 / 60.0, deg_to_rad(-179.0))
	failures += _check(roll.angle > deg_to_rad(179.0), "緩慢回正跨越半圈時走短弧")
	roll.angle = PI * 0.5
	roll.step(Basis.IDENTITY, 0.0, model, 1.0 / 60.0, 0.0)
	failures += _check(is_equal_approx(PI * 0.5 - roll.angle, model.hull_level_limit / 60.0), "艦體回正速度受限")
	print("飛行手感測試：%d 項失敗" % failures)
	quit(failures)


func _check(passed: bool, label: String) -> int:
	print(("通過  " if passed else "失敗  ") + label)
	return 0 if passed else 1
