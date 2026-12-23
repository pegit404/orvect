extends CanvasLayer
## 掛載於 PauseMenu，子節點見 pause_menu.tscn。飛行場景需指定 FlightHud。
@export var hud: CanvasLayer
@onready var actions: VBoxContainer = %Actions
@onready var settings: VBoxContainer = %Settings
@onready var show_hud: CheckButton = %SettingsPanel/ShowHud
@onready var confirm: ConfirmationDialog = %Confirm

const MAIN_SCENE: String = "res://scenes/main/main.tscn"
var captured_before_pause: bool = false
var quitting: bool = false


func _ready() -> void:
	visible = false
	(%Resume as Button).pressed.connect(_resume)
	(%Options as Button).pressed.connect(_open_settings)
	(%Back as Button).pressed.connect(_back)
	(%Home as Button).pressed.connect(_ask_leave.bind(false))
	(%Quit as Button).pressed.connect(_ask_leave.bind(true))
	confirm.confirmed.connect(_leave)
	Preferences.changed.connect(_apply_hud)
	_apply_hud()


func _apply_hud() -> void:
	hud.visible = Preferences.hud


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause_flight") or confirm.visible:
		return
	get_viewport().set_input_as_handled()
	if not visible:
		captured_before_pause = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		visible = true
		(%Resume as Button).grab_focus()
	elif settings.visible:
		_back()
	else:
		_resume()


func _resume() -> void:
	visible = false
	get_tree().paused = false
	if captured_before_pause:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _open_settings() -> void:
	actions.hide()
	settings.show()
	(%Heading as Label).text = "遊戲設定"
	show_hud.grab_focus()


func _back() -> void:
	settings.hide()
	actions.show()
	(%Heading as Label).text = "飛行暫停"
	(%Options as Button).grab_focus()


func _ask_leave(exit_game: bool) -> void:
	quitting = exit_game
	confirm.title = "離開遊戲" if quitting else "返回主畫面"
	confirm.ok_button_text = confirm.title
	confirm.popup_centered()


func _leave() -> void:
	var tree: SceneTree = get_tree()
	tree.paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if quitting:
		tree.quit()
	elif tree.change_scene_to_file(MAIN_SCENE) != OK:
		tree.paused = true
		(%Heading as Label).text = "無法載入主畫面"


func _exit_tree() -> void:
	if visible:
		get_tree().paused = false
