class_name Hull
extends Node
# 掛載於 Node。不需要子節點。

signal changed(current: float, maximum: float)
signal depleted

var maximum: float = 0.0
var current: float = 0.0
# 僅用於關卡內的傷害吸收，與劇情護盾分開。
var shield: float = 0.0


## 數值來自 data/ship_stats.json 的 hull。
func configure(data: Dictionary) -> void:
	maximum = float(data["maximum"])
	restore()


func take_damage(amount: float) -> void:
	if amount <= 0.0 or current <= 0.0:
		return
	var absorbed: float = minf(shield, amount)
	shield -= absorbed
	if absorbed == amount:
		return
	current = maxf(current - (amount - absorbed), 0.0)
	changed.emit(current, maximum)
	if current <= 0.0:
		depleted.emit()


func restore() -> void:
	shield = 0.0
	current = maximum
	changed.emit(current, maximum)
