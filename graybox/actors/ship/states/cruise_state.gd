extends ShipState
# 掛載於 Node，節點名稱 Cruise。


func physics_update(delta: float) -> StringName:
	ship.energy.recover(delta)
	if not ship.boost_held:
		ship.energy.locked = false
	ship.fly(false, delta)
	if ship.boost_held and not ship.move_input.is_zero_approx() and ship.energy.can_boost():
		return &"Boost"
	return &""
