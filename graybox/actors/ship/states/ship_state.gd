class_name ShipState
extends Node
# 掛載於 Node，父節點為 ShipStateMachine。各狀態繼承此類別。

var ship: Ship


func enter() -> void:
	pass


# 回傳下一個狀態的節點名稱；不切換時回傳空字串。
func physics_update(_delta: float) -> StringName:
	return &""
