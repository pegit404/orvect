extends Node
## 掛載於 Node，無預設子節點。
## 電腦鍵盤滑鼠操作（自動載入，名稱 InputSetup）。
## 依 docs/ORVECT-design.md「電腦飛行操作修訂」設定；按鍵仍是暫定，要改鍵位就改這裡。
## 遊戲程式一律用動作名稱（例如 "move_forward"），不要直接判斷按鍵。

const KEY_ACTIONS := {
	"pause_flight": [KEY_ESCAPE],
	"move_forward": [KEY_W],
	"move_back": [KEY_S],
	"move_left": [KEY_A],
	"move_right": [KEY_D],
	"move_up": [KEY_SPACE],
	"move_down": [KEY_CTRL, KEY_X],
	"roll_left": [KEY_Q],
	"roll_right": [KEY_E],
	"auto_level": [KEY_H],
	"boost": [KEY_SHIFT],
	"free_look": [KEY_ALT],
	"assist_toggle": [KEY_B],
	"view_toggle": [KEY_V],
	"searchlight_toggle": [KEY_L], # 暫定艦首探照燈開關
	"beacon_deploy": [KEY_G],
	"beacon_recall": [KEY_R],
	"beacon_return": [KEY_T], # 暫定切換返航引導
	"interact": [KEY_F],
}

const MOUSE_ACTIONS := {
	"fire_laser": [MOUSE_BUTTON_LEFT],
	"charge_cannon": [MOUSE_BUTTON_RIGHT],
	"map_select": [MOUSE_BUTTON_LEFT],
	"skip_cutscene": [MOUSE_BUTTON_LEFT],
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
