@tool
extends Control
# 掛載於 Control。不需要子節點。以控制項中心繪製十字準星。

@export var color: Color = Color(0.95, 0.94, 0.9, 1.0)
@export var outline_color: Color = Color(0.02, 0.02, 0.02, 0.8)
@export var gap: float = 5.0
@export var arm_length: float = 10.0
@export var thickness: float = 2.0


func _draw() -> void:
	var center: Vector2 = size * 0.5
	# 先畫深色外框，讓準星在明亮背景上仍清楚。
	_draw_cross(center, outline_color, 1.0)
	_draw_cross(center, color, 0.0)


func _draw_cross(center: Vector2, tint: Color, grow: float) -> void:
	for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(center + direction * (gap - grow), center + direction * (gap + arm_length + grow),
			tint, thickness + grow * 2.0)
