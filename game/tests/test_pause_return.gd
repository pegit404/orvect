extends SceneTree
## 獨立測試，切換場景期間保留測試控制權。
const PATH: String = "user://test_pause_return.json"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var state: Node = root.get_node("GameState")
	state.open_save(PATH)
	change_scene_to_file("res://scenes/levels/flight_test.tscn")
	await scene_changed
	var menu: CanvasLayer = current_scene.get_node("PauseMenu") as CanvasLayer
	var event: InputEventAction = InputEventAction.new()
	event.action = "pause_flight"
	event.pressed = true
	root.push_input(event)
	(menu.get_node("%Home") as Button).pressed.emit()
	var dialog: ConfirmationDialog = menu.get_node("%Confirm") as ConfirmationDialog
	var prompted: bool = paused and dialog.visible
	dialog.get_ok_button().pressed.emit()
	await process_frame
	await process_frame
	var success: bool = prompted and not paused and current_scene != null and current_scene.scene_file_path == "res://scenes/main/main.tscn" and current_scene.can_process()
	for path: String in [PATH, "user://test_pause_return.backup.json", "user://test_pause_return.tmp.json"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	print("PASS 返回主畫面並解除暫停" if success else "FAIL 返回主畫面")
	quit(0 if success else 1)
