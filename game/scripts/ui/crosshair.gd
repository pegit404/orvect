@tool
extends Control
# 掛載於 Control。不需要子節點。以控制項中心繪製十字準星。

@export var color: Color = Color(0.95, 0.94, 0.9, 1.0)
@export var outline_color: Color = Color(0.02, 0.02, 0.02, 0.8)
@export var gap: float = 5.0
@export var arm_length: float = 10.0
@export var thickness: float = 2.0


var charge: float = 0.0:
	set(value):
		if charge != value:
			charge = value
			queue_redraw()


func _draw() -> void:
	var center: Vector2 = size * 0.5
	# 先畫深色外框，讓準星在明亮背景上仍清楚。
	_draw_cross(center, outline_color, 1.0)
	_draw_cross(center, color, 0.0)
	if charge > 0.0:
		var start: float = -PI * 0.5
		var tint: Color = Color(1.0, 0.67, 0.23) if charge < 1.0 else Color.WHITE
		draw_arc(center, 23, start, start + TAU, 80, outline_color, 5, true)
		draw_arc(center, 23, start, start + TAU * charge, 80, tint, 3, true)
		var label: String = "放開發射" if charge >= 1.0 else "主砲 %d%%" % floori(charge * 100)
		var pos: Vector2 = center + Vector2(-60, 46)
		draw_string_outline(get_theme_default_font(), pos, label, HORIZONTAL_ALIGNMENT_CENTER, 120, 16, 4, outline_color)
		draw_string(get_theme_default_font(), pos, label, HORIZONTAL_ALIGNMENT_CENTER, 120, 16, tint)


func _draw_cross(center: Vector2, tint: Color, grow: float) -> void:
	for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(center + direction * (gap - grow), center + direction * (gap + arm_length + grow),
			tint, thickness + grow * 2.0)
