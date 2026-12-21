class_name ShipStateMachine
extends Node
# 掛載於 Node。子節點為 ShipState：Cruise、Boost、Disabled。

signal state_changed(previous: StringName, current: StringName)

var current: ShipState


func setup(ship: Ship) -> void:
	for child: Node in get_children():
		(child as ShipState).ship = ship
	current = get_node("Cruise") as ShipState
	current.enter()


func is_in(state_name: StringName) -> bool:
	return current.name == state_name


func change_state(state_name: StringName) -> void:
	if is_in(state_name):
		return
	var previous: StringName = current.name
	current = get_node(NodePath(state_name)) as ShipState
	current.enter()
	state_changed.emit(previous, state_name)


func physics_update(delta: float) -> void:
	var next: StringName = current.physics_update(delta)
	if next != &"":
		change_state(next)
