extends ColorRect
## 掛在測試場景的 ColorRect，無預設子節點。所有控制項在此建立。
## 暫定以按鈕模擬同帳號綁定，兩端各自讀取服務快照。

const Service := preload("res://scripts/core/mock_task_sync.gd")
const DAY: String = "2026-12-22"
const DEVICES: Dictionary = {"phone": "手機", "pc": "PC"}
var service: Service
var totals: Dictionary[String, Label] = {}
var task_counts: Dictionary[String, Label] = {}
var bars: Dictionary[String, ProgressBar] = {}
var actions: Dictionary = {}
var binding: Button
var message: Label


func _ready() -> void:
	var center: CenterContainer = CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout: VBoxContainer = VBoxContainer.new()
	center.add_child(layout)
	layout.add_theme_constant_override("separation", 18)
	_label(layout, "ORVECT   /   任務同步測試", 32)
	_label(layout, "單機模擬　•　結算日 " + DAY + "　•　不寫入遊戲進度", 17)
	var controls: HBoxContainer = HBoxContainer.new()
	layout.add_child(controls)
	binding = _button(controls, "綁定同一測試帳號", _bind_devices)
	_button(controls, "重設模擬", _reset)
	var columns: HBoxContainer = HBoxContainer.new()
	layout.add_child(columns)
	columns.add_theme_constant_override("separation", 36)
	service = Service.new(DAY)
	for device: String in DEVICES:
		var card: VBoxContainer = VBoxContainer.new()
		columns.add_child(card)
		card.custom_minimum_size.x = 360
		card.add_theme_constant_override("separation", 10)
		_label(card, DEVICES[device], 22)
		totals[device] = _label(card, "", 26)
		totals[device].modulate = Color("ffbc60")
		bars[device] = ProgressBar.new()
		card.add_child(bars[device])
		bars[device].max_value = service.rules.daily_distance_cap
		bars[device].show_percentage = false
		bars[device].custom_minimum_size.y = 10
		task_counts[device] = _label(card, "", 18)
		actions[device] = {}
		for id: String in service.tasks:
			actions[device][id] = _button(card, "", _submit.bind(device, id))
	message = _label(layout, "", 18)
	_refresh("請先綁定，再交替點選兩端的任務。")


func _label(parent: Control, value: String, font_size: int) -> Label:
	var label: Label = Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func _button(parent: Control, title: String, callback: Callable) -> Button:
	var button: Button = Button.new()
	button.text = title
	button.custom_minimum_size.y = 48
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _reset() -> void:
	service = Service.new(DAY)
	_refresh("模擬已重設，請重新綁定。")


func _bind_devices() -> void:
	for device: String in DEVICES:
		service.bind_device(device, "demo")
	_refresh("已綁定測試帳號 demo。點選已完成的任務可測試重送。")


func _submit(device: String, id: String) -> void:
	var result: Dictionary = service.submit(device, DAY, id)
	var outcome: String = "已完成，增加 %d 燃料" % result.added
	if result.status == "duplicate":
		outcome = "重送，未重複發放"
	elif result.status == "rejected":
		outcome = "未受理"
	elif result.added == 0:
		outcome = "已完成，今日燃料已滿"
	_refresh("%s　／　%s　／　%s" % [DEVICES[device], service.tasks[id].title, outcome])


func _refresh(status: String) -> void:
	message.text = status
	for device: String in DEVICES:
		var data: Dictionary = service.snapshot(device)
		var linked: bool = not data.is_empty()
		task_counts[device].visible = linked
		task_counts[device].text = "今日任務　已完成 %d / %d 項" % [data.completed.size(), service.tasks.size()] if linked else ""
		binding.disabled = linked
		bars[device].value = data.get("fuel", 0)
		totals[device].text = "%d / %d 燃料" % [data.fuel, service.rules.daily_distance_cap] if linked else "尚未綁定"
		for id: String in service.tasks:
			var task: Dictionary = service.tasks[id]
			var button: Button = actions[device][id]
			button.disabled = not linked
			var caption: String = "＋%d" % service.rules.fuel_by_size[task.size]
			if linked and data.completed.has(id):
				caption = "已完成・重送"
			button.text = "%s　%s" % [task.title, caption]
