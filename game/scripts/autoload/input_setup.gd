extends Node
## 電腦鍵盤滑鼠操作（自動載入，名稱 InputSetup）。
## 依 docs/ORVECT-design.md「電腦飛行操作修訂」設定；按鍵仍是暫定，要改鍵位就改這裡。
## 遊戲程式一律用動作名稱（例如 "move_forward"），不要直接判斷按鍵。

const KEY_ACTIONS := {
	"move_forward": [KEY_W],
	"move_back": [KEY_S],
	"move_left": [KEY_A],
	"move_right": [KEY_D],
	"move_up": [KEY_SPACE],
	"move_down": [KEY_CTRL, KEY_X],
	"roll_left": [KEY_Q],
	"roll_right": [KEY_E],
	"boost": [KEY_SHIFT],
	"free_look": [KEY_ALT],
	"assist_toggle": [KEY_B],
	"view_toggle": [KEY_V],
	"target_lock": [KEY_T],
	"skill_1": [KEY_1],
	"skill_2": [KEY_2],
	"interact": [KEY_F],
	"warp": [KEY_C],
}

const MOUSE_ACTIONS := {
	"target_lock": [MOUSE_BUTTON_MIDDLE],
}


func _ready() -> void:
	for action: String in KEY_ACTIONS:
		for keycode in KEY_ACTIONS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = keycode
			_add_event(action, event)
	for action: String in MOUSE_ACTIONS:
		for button in MOUSE_ACTIONS[action]:
			var event := InputEventMouseButton.new()
			event.button_index = button
			_add_event(action, event)


func _add_event(action: String, event: InputEvent) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)
