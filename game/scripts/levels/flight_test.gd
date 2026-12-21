extends Node3D
## 飛行測試場（A1.4 第一步）：只有飛行操作，沒有戰鬥、敵人或任務。
## 場景裡的小行星、星點、月球只是讓你感覺到移動的參考物，位置是隨機產生的暫定佈置。

const PlayerShip := preload("res://scripts/ships/player_ship.gd")
const ChaseCamera := preload("res://scripts/ships/chase_camera.gd")
const PLAYER_SHIP_SCENE := preload("res://scenes/ships/player_ship.tscn")

## 暫定佈置數量與範圍（場景佈置，不是遊戲平衡數值）。
const ASTEROID_COUNT := 400
const ASTEROID_RANGE := 400.0
const STAR_COUNT := 1500
const STAR_DISTANCE := 2500.0

const HELP_TEXT := "點擊畫面：鎖定滑鼠　Esc：釋放滑鼠（再按一次回主畫面）\nW/S 前後　A/D 左右　Space/Ctrl 升降　Q/E 滾轉\n滑鼠 轉向　Shift 衝刺　按住 Alt 環視"

var _ship: PlayerShip
var _camera: ChaseCamera
var _hud := Label.new()


func _ready() -> void:
	_build_environment()
	_build_asteroids()
	_build_stars()
	_build_moon()

	_ship = PLAYER_SHIP_SCENE.instantiate() as PlayerShip
	add_child(_ship)

	_camera = ChaseCamera.new()
	_camera.far = 6000.0
	add_child(_camera)
	_camera.configure(_ship, _ship.model)
	_camera.make_current()

	var layer := CanvasLayer.new()
	add_child(layer)
	_hud.position = Vector2(24.0, 20.0)
	layer.add_child(_hud)


func _process(_delta: float) -> void:
	_hud.text = "速度：%d\n飛行輔助：%s（B 切換）\n視角：%s（V 切換）\n\n%s" % [
		int(_ship.current_speed()),
		_ship.assist_name(),
		_camera.view_name(),
		HELP_TEXT,
	]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.is_pressed() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			get_tree().change_scene_to_file("res://scenes/main/main.tscn")


func _build_environment() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#05070f")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#3a4a6a")
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35.0, 40.0, 0.0)
	add_child(sun)


func _build_asteroids() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var mesh := SphereMesh.new()
	mesh.radial_segments = 12
	mesh.rings = 6
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#6b6f7a")
	mesh.material = material

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = ASTEROID_COUNT
	for i: int in ASTEROID_COUNT:
		var position_in_field := Vector3(
			rng.randf_range(-ASTEROID_RANGE, ASTEROID_RANGE),
			rng.randf_range(-ASTEROID_RANGE, ASTEROID_RANGE),
			rng.randf_range(-ASTEROID_RANGE, ASTEROID_RANGE)
		)
		if position_in_field.length() < 30.0:
			position_in_field = position_in_field.normalized() * 30.0 + Vector3(0.0, 0.0, -40.0)
		var spin := Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
		var size: float = rng.randf_range(1.0, 7.0)
		var shape := Basis.from_euler(spin).scaled(Vector3(size, size * rng.randf_range(0.6, 1.0), size))
		multimesh.set_instance_transform(i, Transform3D(shape, position_in_field))

	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	add_child(instance)


func _build_stars() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var mesh := SphereMesh.new()
	mesh.radius = 3.0
	mesh.height = 6.0
	mesh.radial_segments = 4
	mesh.rings = 2
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("#dfe8ff")
	mesh.material = material

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = STAR_COUNT
	for i: int in STAR_COUNT:
		var direction := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
		if direction.length() < 0.01:
			direction = Vector3.UP
		multimesh.set_instance_transform(i, Transform3D(Basis(), direction.normalized() * STAR_DISTANCE))

	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	add_child(instance)


func _build_moon() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 300.0
	mesh.height = 600.0
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#b9bcc4")
	mesh.material = material
	var moon := MeshInstance3D.new()
	moon.mesh = mesh
	moon.position = Vector3(400.0, -150.0, -2000.0)
	add_child(moon)
