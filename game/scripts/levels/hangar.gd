extends Node3D
## 序章《喚醒沉睡的星艦》：第七維修機庫。喚醒 AI 核心，並用維修材料修復其餘四個系統。
## 掛載於 Node3D（scenes/levels/hangar.tscn 的根節點）。
## StarterShip 是含餘燼號與機庫的整合模型，內含 CoreLift 與 ServiceSweep。
## FoldingShip（Node3D）需有 AnimationPlayer、五段 Ember 艦體及折疊裝備。
## Bus 為艦體導光燈，FixedCamera 固定取景，Core 照亮核心，Mechanism 播放機械聲。
## 船體修復演出由 hull_repair.gd 負責（簡短版，暫定）。
## 尚未加入：自訂名稱、飛行教學、正式啟航。

const PrologueRules := preload("res://scripts/core/prologue_rules.gd")
## StarterShip 的 Entry_Sign 由舊化門組取代。門組含 DoorPort、DoorStarboard、HangarName。
const GATE: PackedScene = preload("res://assets/models/ember/hangar_gate_07.glb")
const WeaponRepair := preload("res://scripts/levels/weapon_repair.gd")
const NavRepair := preload("res://scripts/levels/nav_repair.gd")
const PowerRepair := preload("res://scripts/levels/power_repair.gd")
const HullRepair := preload("res://scripts/levels/hull_repair.gd")
const MAIN_SCENE: String = "res://scenes/main/main.tscn"
const THEME: Theme = preload("res://assets/theme/orvect_theme.tres")
## 機庫全景的鏡頭；OVERVIEW_OFFSET 為右側修復清單保留空間。
const OVERVIEW_POSITION: Vector3 = Vector3(-36, 26, 53)
const OVERVIEW_TARGET: Vector3 = Vector3(0, 5.7, -2)
const OVERVIEW_OFFSET: float = 8.0
@onready var dock: Node3D = $StarterShip
@onready var bus: Node3D = $Bus
@onready var camera: Camera3D = $FixedCamera
@onready var core_light: OmniLight3D = $Core
@onready var mechanism: AudioStreamPlayer = $Mechanism
@onready var folding_ship: Node3D = $FoldingShip
@onready var deck: AnimationPlayer = $FoldingShip/AnimationPlayer
var _fold_button: Button
var _folded: bool = false
var _modules: Array[Node3D] = []
var _service_nodes: Array[Node3D] = []
var _repair_controls: Array[Control] = []
var _anim: AnimationPlayer
var _hull_repair: HullRepair
var _weapon_repair: WeaponRepair
var _weapon_replay: Button
var _nav_repair: NavRepair
var _nav_replay: Button
var _power_repair: PowerRepair
var _power_replay: Button
var _replay: Button
var _wake_time: float = 0.0
var _panel: PanelContainer
var _part_buttons: Dictionary[String, Button] = {}
var _materials: Label
var _status: Label
var _subtitle_panel: PanelContainer
var _subtitle: Label
## 正在播放第幾句喚醒播報；-1 表示沒有在播放。
var _line_index: int = -1
var _line_timer: float = 0.0


const VoicePlayer := preload("res://scripts/ui/ai_voice.gd")
var _speaker: VoicePlayer = VoicePlayer.new()


func _ready() -> void:
	add_child(_speaker)
	# 鏡頭與機械臂每一格都由程式直接指定位置，不需要物理補間，否則鏡頭會頓。
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_setup_dock()
	_install_folding_ship()
	_build_ui()
	_hull_repair = HullRepair.new()
	add_child(_hull_repair)
	_hull_repair.setup(GameState.prologue_rules.hull_repair, camera, _anim, dock, GameState.repaired_parts.has("hull"))
	_hull_repair.line_shown.connect(_on_repair_line)
	_hull_repair.finished.connect(_panel.show)
	_weapon_repair = WeaponRepair.new()
	add_child(_weapon_repair)
	_weapon_repair.setup(camera)
	_weapon_repair.line_shown.connect(_on_repair_line)
	_weapon_repair.finished.connect(_panel.show)
	_nav_repair = NavRepair.new()
	add_child(_nav_repair)
	_nav_repair.setup(camera, _subtitle_panel, GameState.repaired_parts.has("nav_radar"))
	_nav_repair.line_shown.connect(_on_repair_line)
	_nav_repair.finished.connect(_panel.show)
	_power_repair = PowerRepair.new()
	add_child(_power_repair)
	_power_repair.setup(camera, GameState.repaired_parts.has("power"))
	_power_repair.line_shown.connect(_on_repair_line)
	_power_repair.finished.connect(_panel.show)
	_service_nodes.assign([_nav_repair, _power_repair, core_light, dock.get_node("Hoist_Core"),
			dock.get_node("Hoist_Socket"), dock.get_node("Hoist_Lid")])
	GameState.prologue_changed.connect(_refresh)
	if GameState.is_ai_awake():
		_finish_wake()
		_show_subtitle("AI 核心：已上線")
	_refresh()


func _process(delta: float) -> void:
	if _line_index >= 0:
		_wake_time += delta
		_pose(_wake_time)
	elif _hull_repair.active:
		_hull_repair.advance(delta)
	elif _weapon_repair.active:
		_weapon_repair.advance(delta)
	elif _nav_repair.active:
		_nav_repair.advance(delta)
	elif _power_repair.active:
		_power_repair.advance(delta)
	elif GameState.is_ai_awake():
		_anim.advance(delta)
	if _line_index >= 0:
		_line_timer += delta
		if _line_timer >= GameState.prologue_rules.line_seconds:
			_next_line()


func _unhandled_input(event: InputEvent) -> void:
	# 修復演出可以跳過：點一下畫面，或按 Enter／空白鍵。
	if _hull_repair.active or _power_repair.active or _nav_repair.active or _weapon_repair.active:
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("skip_cutscene"):
			if _weapon_repair.active:
				_weapon_repair.skip()
			elif _nav_repair.active:
				_nav_repair.skip()
			elif _power_repair.active:
				_power_repair.skip()
			else:
				_hull_repair.skip()
		return
	# 播報可以跳過：按 Enter／空白鍵，或點一下字幕。
	if _line_index >= 0 and event.is_action_pressed("ui_accept"):
		_next_line()


func _on_part_pressed(part_id: String) -> void:
	if part_id == GameState.prologue_rules.first_part_id:
		if GameState.repair_part(part_id):
			_start_lines()
	else:
		var cost: int = GameState.prologue_rules.material_cost(part_id)
		if GameState.repair_materials < cost:
			_status.text = "%s：需要 %d 份材料，目前 %d 份。完成自律任務可獲得材料。" % [GameState.prologue_rules.part_name(part_id), cost, GameState.repair_materials]
			return
		if GameState.repair_part(part_id):
			_status.text = "%s 修復完成！已扣除 %d 份材料。" % [GameState.prologue_rules.part_name(part_id), cost]
			if part_id == "hull":
				_play_hull_repair()
			elif part_id == "weapons":
				_play_weapon_repair()
			elif part_id == "nav_radar":
				_play_nav_repair()
			elif part_id == "power":
				_play_power_repair()
			else:
				_show_subtitle("%s：修復完成" % GameState.prologue_rules.part_name(part_id))


func _play_weapon_repair() -> void:
	_panel.hide()
	_subtitle_panel.hide()
	_weapon_repair.start(OVERVIEW_TARGET)


func _play_nav_repair() -> void:
	_panel.hide()
	_subtitle_panel.hide()
	_nav_repair.start()


func _play_power_repair() -> void:
	_panel.hide()
	_subtitle_panel.hide()
	_power_repair.start()


func _play_hull_repair() -> void:
	_panel.hide()
	_subtitle_panel.hide()
	_hull_repair.start(OVERVIEW_POSITION, OVERVIEW_TARGET, OVERVIEW_OFFSET)


func _on_repair_line(text: String) -> void:
	if text.is_empty():
		_subtitle_panel.hide()
	else:
		_show_subtitle(text)


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(MAIN_SCENE)


func _start_lines() -> void:
	_panel.hide()
	_wake_time = 0.0
	mechanism.play()
	_line_index = 0
	_line_timer = 0.0
	_show_wake_line()


func _next_line() -> void:
	_line_index += 1
	_line_timer = 0.0
	if _line_index >= GameState.prologue_rules.wake_lines.size():
		# 播完後保留最後一句「艦長，歡迎回來。」
		_line_index = -1
		_finish_wake()
		return
	_wake_time = maxf(_wake_time, _line_index * GameState.prologue_rules.line_seconds)
	_pose(_wake_time)
	if mechanism.playing:
		mechanism.seek(_wake_time)
	_show_wake_line()


## 系統播報用較淡的字，問候用正常亮度，讓「艦長，歡迎回來。」成為唯一突出的一句。
func _show_wake_line() -> void:
	var rules: PrologueRules = GameState.prologue_rules
	_show_subtitle(rules.wake_lines[_line_index], not rules.is_greeting(_line_index))
	if rules.is_greeting(_line_index):
		_speaker.say("greeting")


func _show_subtitle(text: String, muted: bool = false) -> void:
	_subtitle.text = text
	_subtitle.theme_type_variation = &"MutedLabel" if muted else &""
	_subtitle_panel.visible = true


func _refresh() -> void:
	var awake: bool = GameState.is_ai_awake()
	for part: Dictionary in GameState.prologue_rules.parts:
		var part_id: String = str(part["id"])
		var button: Button = _part_buttons[part_id]
		var state: String
		if GameState.repaired_parts.has(part_id):
			state = "已修復"
		elif part_id == GameState.prologue_rules.first_part_id:
			state = "可喚醒"
		elif awake:
			state = "需 %d 份材料" % GameState.prologue_rules.material_cost(part_id)
		else:
			state = "需先喚醒 AI 核心"
		# 只有還沒喚醒的 AI 核心用醒目的主要按鈕，修好後和其他列一致。
		button.theme_type_variation = &"PrimaryButton" if state == "可喚醒" else &""
		button.text = "%s　%s　｜　%s" % [part["stage"], part["name"], state]
		button.disabled = GameState.repaired_parts.has(part_id) or not GameState.prologue_rules.can_repair(part_id, GameState.repaired_parts)
	_weapon_replay.visible = OS.is_debug_build() and GameState.repaired_parts.has("weapons")
	_nav_replay.visible = OS.is_debug_build() and GameState.repaired_parts.has("nav_radar")
	_power_replay.visible = OS.is_debug_build() and GameState.repaired_parts.has("power")
	_replay.visible = OS.is_debug_build() and GameState.repaired_parts.has("hull")
	_materials.text = "維修材料　%d 份　（今日取得 %d / %d）" % [GameState.repair_materials, GameState.materials_today, GameState.prologue_rules.daily_material_cap]
	_status.text = "AI 核心已上線。其餘系統順序自由。" if awake else "先喚醒 AI 核心，其餘系統才能修復。"


func _install_folding_ship() -> void:
	# 保留原機庫的定位、左翼拆板與維修機械臂，換上新版網格與烘焙材質。
	folding_ship.transform = dock.transform * (dock.get_node("EmberHull") as Node3D).transform
	for child: Node in folding_ship.get_children():
		if not child is Node3D:
			continue
		if child.name.begins_with("Ember"):
			var slot: MeshInstance3D = dock.get_node(NodePath(child.name)) as MeshInstance3D
			for index: int in slot.get_surface_override_material_count():
				slot.set_surface_override_material(index, null)
			slot.mesh = (child as MeshInstance3D).mesh
			child.free()
		elif child.name.begins_with("Exhaust_") or child.name.begins_with("03_"):
			# 機庫沿用可校準的雙砲，不需要飛行尾焰。
			child.hide()
		else:
			_modules.append(child)
			child.visible = child.name.begins_with("MastBase")
	folding_ship.show()
	deck.play(&"DeckFold")
	deck.seek(deck.current_animation_length * 0.5, true)
	deck.pause()
	deck.animation_finished.connect(_on_fold_finished)


func _toggle_deck() -> void:
	if deck.is_playing():
		return
	_fold_button.disabled = true
	_folded = not _folded
	for control: Control in _repair_controls:
		control.hide()
	for item: Node3D in _service_nodes:
		item.hide()
	bus.hide()
	# 維修用渦輪與反應爐同屬一組，收納時改顯示折疊版的固定渦輪。
	for module: Node3D in _modules:
		var powered: bool = module.name == &"LightRails" or module.name.begins_with("CoreCarrier")
		module.visible = not powered or GameState.is_ai_awake()
	var length: float = deck.get_animation(&"DeckFold").length
	deck.play_section(&"DeckFold", length * 0.5 if _folded else 0.0, length if _folded else length * 0.5)
	deck.advance(0.0)


func _on_fold_finished(_clip: StringName) -> void:
	_fold_button.disabled = false
	_fold_button.text = "展開艦面" if _folded else "收納艦面"
	if _folded:
		return
	for module: Node3D in _modules:
		module.visible = module.name.begins_with("MastBase")
	for item: Node3D in _service_nodes:
		item.show()
	bus.visible = GameState.is_ai_awake()
	for control: Control in _repair_controls:
		control.show()
	_refresh()


func _setup_dock() -> void:
	var old_sign: Node3D = dock.find_child("Entry_Sign", true, false) as Node3D
	if old_sign:
		old_sign.hide()
	var gate: Node3D = GATE.instantiate() as Node3D
	dock.add_child(gate)
	gate.position.z = -29.44
	gate.rotation.x = PI / 2.0
	_anim = dock.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_anim.play("CoreLift")
	for i: int in range(-27, 30, 6):
		for side: int in range(2):
			if side == 0 and absi(i) < 13:
				continue
			var lamp: SpotLight3D = SpotLight3D.new()
			add_child(lamp)
			lamp.position = Vector3(i, 12.44, -28) if side == 0 else Vector3(28, 12.44, -i)
			lamp.light_color = Color("ffdaa7")
			lamp.light_energy = 5.5
			lamp.spot_range = 12.0
			lamp.spot_angle = 44.0
			lamp.look_at(lamp.position + (Vector3(0, -6, -2) if side == 0 else Vector3(2, -6, 0)))
	_pose(0.0)


func _pose(seconds: float) -> void:
	# 前半段為拆卸，從懸停位置接回裝。
	_anim.seek(minf(4.0 + seconds, 8.0), true)
	bus.visible = seconds >= 4.25
	for node: Node3D in bus.get_children():
		var delay: float = 4.25 if node.name == &"SocketBus" else 4.72 + 0.42 * int(node.name.get_slice("_", 1))
		node.visible = seconds >= delay
		node.scale = Vector3.ONE * maxf(0.0001, smoothstep(delay, delay + 0.21, seconds))
	core_light.light_energy = 2.5 * smoothstep(4.25, 4.7, seconds)
	var detail: bool = _line_index >= 0 and seconds < 4.0
	camera.position = Vector3(-14, 14.8, 19) if detail else OVERVIEW_POSITION
	camera.look_at(Vector3(0, 9.75, 0.84) if detail else OVERVIEW_TARGET)
	camera.h_offset = 0.0 if _line_index >= 0 else OVERVIEW_OFFSET


func _finish_wake() -> void:
	_pose(12.0)
	mechanism.stop()
	_panel.show()
	_anim.get_animation("ServiceSweep").loop_mode = Animation.LOOP_LINEAR
	_anim.play("ServiceSweep")
	_anim.advance(0.0)


func _build_ui() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)
	var root: Control = Control.new()
	root.theme = THEME
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)

	# 右側：部位清單。
	var panel: PanelContainer = PanelContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -400.0
	panel.offset_right = -24.0
	panel.offset_top = 24.0
	# 文字較長時往左延伸，不超出畫面右側。
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	root.add_child(panel)
	_panel = panel
	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	panel.add_child(rows)

	var title: Label = Label.new()
	title.text = "Chapter 00｜喚醒沉睡的星艦"
	title.add_theme_font_size_override("font_size", 22)
	rows.add_child(title)
	var place: Label = Label.new()
	place.text = "地球・第七維修機庫"
	place.theme_type_variation = &"MutedLabel"
	rows.add_child(place)

	_materials = Label.new()
	_materials.tooltip_text = "完成今日任務可取得：小型 %d、中型 %d、大型 %d 份" % [
		int(GameState.prologue_rules.materials_by_task_size["small"]),
		int(GameState.prologue_rules.materials_by_task_size["medium"]),
		int(GameState.prologue_rules.materials_by_task_size["large"]),
	]
	_materials.mouse_filter = Control.MOUSE_FILTER_STOP
	rows.add_child(_materials)

	for part: Dictionary in GameState.prologue_rules.parts:
		var part_id: String = str(part["id"])
		var button: Button = Button.new()
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(_on_part_pressed.bind(part_id))
		rows.add_child(button)
		_part_buttons[part_id] = button

	_status = Label.new()
	_status.theme_type_variation = &"MutedLabel"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(340.0, 0.0)
	rows.add_child(_status)

	# 只在開發版出現，正式匯出的遊戲看不到。
	var replays: GridContainer = GridContainer.new()
	replays.columns = 2
	rows.add_child(replays)
	_replay = Button.new()
	_replay.text = "重播船體修復"
	_replay.pressed.connect(_play_hull_repair)
	replays.add_child(_replay)
	_nav_replay = Button.new()
	_nav_replay.text = "重播導航修復"
	_nav_replay.pressed.connect(_play_nav_repair)
	replays.add_child(_nav_replay)
	_power_replay = Button.new()
	_power_replay.text = "重播能源修復"
	_power_replay.pressed.connect(_play_power_repair)
	replays.add_child(_power_replay)

	_weapon_replay = Button.new()
	_weapon_replay.text = "重播武器校準"
	_weapon_replay.pressed.connect(_play_weapon_repair)
	replays.add_child(_weapon_replay)
	for control: Node in replays.get_children():
		(control as Button).tooltip_text = "開發用，不會重複扣除材料"

	for button: Button in _part_buttons.values():
		_repair_controls.append(button)
	_repair_controls.append(replays)
	_repair_controls.append(_status)
	_fold_button = Button.new()
	_fold_button.text = "收納艦面"
	_fold_button.pressed.connect(_toggle_deck)
	rows.add_child(_fold_button)

	var back: Button = Button.new()
	back.text = "返回起始畫面"
	back.pressed.connect(_on_back_pressed)
	rows.add_child(back)

	# 下方：AI 播報字幕。點一下可跳到下一句。
	_subtitle_panel = PanelContainer.new()
	_subtitle_panel.anchor_left = 0.5
	_subtitle_panel.anchor_right = 0.5
	_subtitle_panel.anchor_top = 1.0
	_subtitle_panel.anchor_bottom = 1.0
	_subtitle_panel.offset_left = -360.0
	_subtitle_panel.offset_right = 360.0
	_subtitle_panel.offset_top = -110.0
	_subtitle_panel.offset_bottom = -36.0
	_subtitle_panel.visible = false
	_subtitle_panel.gui_input.connect(_on_subtitle_input)
	root.add_child(_subtitle_panel)
	_subtitle = Label.new()
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle.add_theme_font_size_override("font_size", 22)
	_subtitle_panel.add_child(_subtitle)


func _on_subtitle_input(event: InputEvent) -> void:
	if _hull_repair.active or _power_repair.active or _nav_repair.active or _weapon_repair.active:
		if event.is_action_pressed("skip_cutscene"):
			if _weapon_repair.active:
				_weapon_repair.skip()
			elif _nav_repair.active:
				_nav_repair.skip()
			elif _power_repair.active:
				_power_repair.skip()
			else:
				_hull_repair.skip()
		return
	if _line_index >= 0 and event is InputEventMouseButton and event.is_pressed():
		_next_line()
