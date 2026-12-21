class_name BoostEnergy
extends Node
# 掛載於 Node。不需要子節點。
# 這是衝刺能量，與現實任務取得的「燃料」無關。

@export var maximum: float = 100.0
@export var drain_rate: float = 30.0
@export var recovery_rate: float = 22.0
@export var recovery_delay: float = 1.0

var current: float = 0.0
# 能量耗盡後，必須先放開衝刺鍵才能再次衝刺。
var locked: bool = false

var _delay_left: float = 0.0


func _ready() -> void:
	restore()


func can_boost() -> bool:
	return not locked and current > 0.0


func drain(delta: float) -> void:
	current = maxf(current - drain_rate * delta, 0.0)
	_delay_left = recovery_delay
	if current <= 0.0:
		locked = true


func recover(delta: float) -> void:
	if _delay_left > 0.0:
		_delay_left -= delta
		return
	current = minf(current + recovery_rate * delta, maximum)


func restore() -> void:
	current = maximum
	locked = false
	_delay_left = 0.0
