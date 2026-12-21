extends SceneTree
## 地面行走原型測試：godot --headless --fixed-fps 60 --path game --script res://tests/test_walk.gd

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var level: Node = (load("res://scenes/levels/walk_test.tscn") as PackedScene).instantiate()
	root.add_child(level)
	var player: CharacterBody3D = level.get_node("Player")
	var follow: Node3D = player.get_node("Follow")
	var visual: Node3D = player.get_node("Visual")
	var camera: Camera3D = follow.get_node("SpringArm3D/Camera3D")
	for key: String in ["move_forward", "move_left", "move_back", "move_right"]:
		assert(InputMap.action_get_events(key).size() == 1)
	for frame: int in range(30):
		await physics_frame
	assert(player.is_on_floor() and camera.is_current())
	Input.action_press("move_right")
	for frame: int in range(40):
		await physics_frame
	Input.action_release("move_right")
	assert(player.position.x > 2.0 and visual.rotation.y < -1.4)
	assert(follow.global_position.x > 0.0 and follow.global_position.x < player.position.x)
	for frame: int in range(60):
		await physics_frame
	assert(absf(camera.global_position.x - player.position.x) < 0.01)
	player.position = Vector3(20, -7, 0)
	for frame: int in range(30):
		await physics_frame
	assert(player.is_on_floor() and player.position.x == 0.0)
	print("PASS")
	quit()
