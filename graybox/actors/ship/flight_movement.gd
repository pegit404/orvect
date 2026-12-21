class_name FlightMovement
extends Node
# 掛載於 Node。不需要子節點。只計算速度，不讀輸入也不判斷狀態。

@export var cruise_speed: float = 24.0
@export var boost_speed: float = 55.0
@export var acceleration: float = 32.0
@export var boost_acceleration: float = 60.0
@export var deceleration: float = 26.0


# local_input：x 右、y 上、z 後（-Z 為機首方向）。
func next_velocity(current: Vector3, local_input: Vector3, orientation: Basis, boosting: bool, delta: float) -> Vector3:
	var limit: float = boost_speed if boosting else cruise_speed
	var target: Vector3 = orientation * local_input.limit_length(1.0) * limit
	var rate: float = deceleration
	if not local_input.is_zero_approx() and current.length() <= limit + 0.01:
		rate = boost_acceleration if boosting else acceleration
	return current.move_toward(target, rate * delta)
