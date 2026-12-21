extends ShipState
# 掛載於 Node，節點名稱 Boost。


func physics_update(delta: float) -> StringName:
	ship.energy.drain(delta)
	ship.fly(true, delta)
	if not ship.boost_held or ship.move_input.is_zero_approx() or not ship.energy.can_boost():
		return &"Cruise"
	return &""
