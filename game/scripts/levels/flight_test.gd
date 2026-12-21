extends Node3D
## 飛行測試場（A1.4）。掛載於 Node3D。只處理滑鼠鎖定與離開；場景內容在 flight_test.tscn。
## 目前有飛行、碰撞與物件互動，還沒有戰鬥、敵人或任務。

const MAIN_SCENE: String = "res://scenes/main/main.tscn"


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_EXIT_TREE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	var captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseButton and event.is_pressed() and not captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if captured:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			get_tree().change_scene_to_file(MAIN_SCENE)
