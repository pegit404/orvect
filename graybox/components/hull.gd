class_name Hull
extends Node
# 掛載於 Node。不需要子節點。

signal changed(current: float, maximum: float)
signal depleted

@export var maximum: float = 100.0

var current: float = 0.0


func _ready() -> void:
	restore()


func take_damage(amount: float) -> void:
	if amount <= 0.0 or current <= 0.0:
		return
	current = maxf(current - amount, 0.0)
	changed.emit(current, maximum)
	if current <= 0.0:
		depleted.emit()


func restore() -> void:
	current = maximum
	changed.emit(current, maximum)
