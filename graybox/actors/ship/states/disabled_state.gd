extends ShipState
# 掛載於 Node，節點名稱 Disabled。停止接受操作；只能由外部呼叫 change_state 離開。


func enter() -> void:
	ship.move_input = Vector3.ZERO
	ship.boost_held = false


func physics_update(delta: float) -> StringName:
	ship.fly(false, delta)
	return &""
