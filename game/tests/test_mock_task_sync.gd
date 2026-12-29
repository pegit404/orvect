extends SceneTree
## 以 --script 執行，不掛節點，無預設子節點。載入 mock_task_sync.tscn 的 ColorRect 畫面。

const Demo := preload("res://tests/mock_task_sync.gd")
var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var screen: Demo = (load("res://tests/mock_task_sync.tscn") as PackedScene).instantiate() as Demo
	root.add_child(screen)
	var service: Demo.Service = screen.service
	_check(screen.actions.phone.focus.disabled and service.submit("phone", Demo.DAY, "focus").status == "rejected", "未綁定不可領取")
	screen.binding.pressed.emit()
	_check_counts(screen, 0)
	_check(not service.bind_device("phone", "other"), "裝置不可直接覆蓋綁定")
	_check(service.submit("pc", "2026-12-21", "focus").status == "rejected", "拒絕不同結算日")
	_check(service.submit("pc", Demo.DAY, "missing").status == "rejected", "拒絕不存在的任務")
	_press(screen, "phone", "focus", 50, 1)
	_press(screen, "pc", "focus", 50, 1)
	_check_counts(screen, 1)
	_check(screen.message.text.contains("未重複發放"), "未滿額時跨端重送")
	_press(screen, "pc", "read", 75, 2)
	_press(screen, "phone", "walk", 100, 3)
	_press(screen, "pc", "walk", 100, 3)
	_check_counts(screen, 3)
	_press(screen, "phone", "plan", 100, 4)
	_check_counts(screen, 4)
	var copy: Dictionary = service.snapshot("pc")
	_check(copy.completed.get("plan", -1) == 0, "滿額後仍記錄完成")
	copy.completed.clear()
	_check(service.snapshot("phone").completed.size() == 4, "裝置修改快照不影響服務")
	service.bind_device("other_device", "other")
	_check(service.submit("other_device", Demo.DAY, "focus").added == 50 and service.snapshot("pc").fuel == 100, "不同帳號獨立結算")
	screen._reset()
	for device: String in Demo.DEVICES:
		_check(not screen.task_counts[device].visible and screen.task_counts[device].text.is_empty(), "重設清除任務進度")
	_check(screen.service.snapshot("phone").is_empty() and not screen.binding.disabled, "重設清除綁定")
	screen.binding.pressed.emit()
	_check(screen.service.snapshot("pc").fuel == 0, "重新綁定從零開始")
	_check_counts(screen, 0)
	print("PASS" if failures == 0 else "FAILED: %d" % failures)
	quit(failures)


func _check_counts(screen: Demo, completed: int) -> void:
	for device: String in Demo.DEVICES:
		var label: Label = screen.task_counts[device]
		_check(label.visible and label.text == "今日任務　已完成 %d / %d 項" % [completed, screen.service.tasks.size()],
				"%s 顯示完成 %d 項" % [device, completed])


func _press(screen: Demo, device: String, id: String, expected: int, version: int) -> void:
	var button: Button = screen.actions[device][id]
	_check(not button.disabled, "已綁定可操作")
	button.pressed.emit()
	for endpoint: String in Demo.DEVICES:
		var data: Dictionary = screen.service.snapshot(endpoint)
		_check(data.fuel == expected and data.version == version and data.completed.has(id)
				and screen.totals[endpoint].text == "%d / 100 燃料" % expected
				and screen.bars[endpoint].value == expected,
				"%s 提交 %s，%s 顯示 %d" % [device, id, endpoint, expected])


func _check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)
