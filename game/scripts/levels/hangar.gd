extends Node3D
## 序章《喚醒沉睡的星艦》：第七維修機庫。這一步只做「喚醒 AI 核心」。
## 掛載於 Node3D（scenes/levels/hangar.tscn 的根節點）。
## 必要子節點：
## - StarterShip（Node3D，餘燼號模型 Vesper_Lift.glb）
## - Cavern（MeshInstance3D，岩窟遠景，不套用顆粒材質）
## - Core（OmniLight3D，AI 核心燈）
## 介面（部位清單、播報字幕、返回按鈕）在程式中建立。
## 燈光通電效果沿用序章預覽 ORVECT_Preview/Dawn.gd。
## 尚未加入：其餘四個系統的材料與修復動畫、自訂名稱、飛行測試、正式啟航。

const PrologueRules := preload("res://scripts/core/prologue_rules.gd")
const MAIN_SCENE: String = "res://scenes/main/main.tscn"
const THEME: Theme = preload("res://assets/theme/orvect_theme.tres")
## 燈光通電速度（每秒），沿用序章預覽的數值，純視覺。
const CHARGE_SPEED: float = 0.52

@onready var ship: Node3D = $StarterShip
@onready var cavern: MeshInstance3D = $Cavern
@onready var core_light: OmniLight3D = $Core

var _elapsed: float = 0.0
var _charge: float = 0.0
var _lamps: Array[StandardMaterial3D] = []
var _part_buttons: Dictionary[String, Button] = {}
var _status: Label
var _subtitle_panel: PanelContainer
var _subtitle: Label
## 正在播放第幾句喚醒播報；-1 表示沒有在播放。
var _line_index: int = -1
var _line_timer: float = 0.0


func _ready() -> void:
	_prepare_materials()
	_build_ui()
	GameState.prologue_changed.connect(_refresh)
	if GameState.is_ai_awake():
		_charge = 1.0
		_show_subtitle("AI 核心：已上線")
	_refresh()


func _process(delta: float) -> void:
	_elapsed += delta
	var target: float = 1.0 if GameState.is_ai_awake() else 0.0
	_charge = move_toward(_charge, target, delta * CHARGE_SPEED)
	var pulse: float = 0.5 + 0.5 * sin(_elapsed * 2.2)
	core_light.light_energy = 0.01 + pulse * 0.02 + 2.5 * _charge
	for i: int in range(_lamps.size()):
		_lamps[i].emission_energy_multiplier = 0.002 + pulse * 0.005 + 1.35 * smoothstep(i * 0.15, 0.55 + i * 0.15, _charge)
	if _line_index >= 0:
		_line_timer += delta
		if _line_timer >= GameState.prologue_rules.line_seconds:
			_next_line()


func _unhandled_input(event: InputEvent) -> void:
	# 播報可以跳過：按 Enter／空白鍵，或點一下字幕。
	if _line_index >= 0 and event.is_action_pressed("ui_accept"):
		_next_line()


func _on_part_pressed(part_id: String) -> void:
	if part_id == GameState.prologue_rules.first_part_id:
		if GameState.repair_part(part_id):
			_start_lines()
	else:
		_status.text = "%s的修復（材料與修復動畫）會在下一步加入。" % GameState.prologue_rules.part_name(part_id)


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(MAIN_SCENE)


func _start_lines() -> void:
	_line_index = 0
	_line_timer = 0.0
	_show_wake_line()


func _next_line() -> void:
	_line_index += 1
	_line_timer = 0.0
	if _line_index >= GameState.prologue_rules.wake_lines.size():
		# 播完後保留最後一句「艦長，歡迎回來。」
		_line_index = -1
		return
	_show_wake_line()


## 系統播報用較淡的字，問候用正常亮度，讓「艦長，歡迎回來。」成為唯一突出的一句。
func _show_wake_line() -> void:
	var rules: PrologueRules = GameState.prologue_rules
	_show_subtitle(rules.wake_lines[_line_index], not rules.is_greeting(_line_index))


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
			state = "可修復"
		else:
			state = "需先喚醒 AI 核心"
		button.text = "%s　%s　｜　%s" % [part["stage"], part["name"], state]
		button.disabled = GameState.repaired_parts.has(part_id) or not GameState.prologue_rules.can_repair(part_id, GameState.repaired_parts)
	_status.text = "AI 核心已上線。其餘系統順序自由。" if awake else "先喚醒 AI 核心，其餘系統才能修復。"


## 沿用序章預覽：艦體發光面改為冷光／暖光燈，其餘表面加上顆粒質感。
func _prepare_materials() -> void:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.frequency = 0.12
	var grain: NoiseTexture2D = NoiseTexture2D.new()
	grain.noise = noise
	grain.seamless = true
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		if node == cavern:
			continue
		var visual: MeshInstance3D = node as MeshInstance3D
		if visual.mesh == null:
			continue
		for surface: int in range(visual.mesh.get_surface_count()):
			var source: StandardMaterial3D = visual.mesh.surface_get_material(surface) as StandardMaterial3D
			if source == null:
				continue
			var material: StandardMaterial3D = source.duplicate() as StandardMaterial3D
			visual.set_surface_override_material(surface, material)
			if material.emission_enabled:
				if ship.is_ancestor_of(visual):
					material.albedo_color = Color(0.022, 0.033, 0.042)
					material.metallic = 0.0
					material.roughness = 0.8
					material.emission = _lamp_color(material.emission)
					_lamps.append(material)
			else:
				material.albedo_texture = grain
				material.uv1_triplanar = true
				material.uv1_scale = Vector3.ONE * 0.37
				material.albedo_color = material.albedo_color.lightened(0.13)


func _lamp_color(original: Color) -> Color:
	if original.b > original.r:
		return Color(0.055, 0.73, 1.0)
	if original.r > original.b:
		return Color(1.0, 0.27, 0.035)
	return Color(0.63, 0.91, 1.0)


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
	root.add_child(panel)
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

	for part: Dictionary in GameState.prologue_rules.parts:
		var part_id: String = str(part["id"])
		var button: Button = Button.new()
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(_on_part_pressed.bind(part_id))
		rows.add_child(button)
		_part_buttons[part_id] = button
	_part_buttons[GameState.prologue_rules.first_part_id].theme_type_variation = &"PrimaryButton"

	_status = Label.new()
	_status.theme_type_variation = &"MutedLabel"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(340.0, 0.0)
	rows.add_child(_status)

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
	if _line_index >= 0 and event is InputEventMouseButton and event.is_pressed():
		_next_line()
