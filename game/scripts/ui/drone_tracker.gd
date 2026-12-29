extends Control
## 掛在 FlightHud/DroneTracker（Control），無子節點。由場景指定 BasaltRuin/Maze。
## 讀取 GeneratedMaze/PatrolDrone、星艦與追蹤鏡頭，不改變武器鎖定。
const Drone := preload("res://scripts/levels/environment/patrol_drone.gd")
const RED: Color = Color("ff5262")
const INK: Color = Color("08121e")
@export var maze: Node3D
var drone: Drone
var detected: bool = false
var locked: bool = false
var distance: float = 0.0
var armor: int = 0
var _point: Vector2
var _half: Vector2
var _clear_view: bool = false


func _ready() -> void:
	hide()
	drone = maze.get_node("GeneratedMaze/PatrolDrone") as Drone


func _physics_process(_delta: float) -> void:
	detected = is_instance_valid(drone) and drone.state != Drone.State.DISABLED and drone._has_target()
	locked = detected and drone.in_firing_cone()
	_clear_view = false
	if not detected:
		hide()
		if not is_instance_valid(drone) or drone.state == Drone.State.DISABLED:
			set_physics_process(false)
			set_process(false)
		return
	distance = drone.global_position.distance_to(drone.ship.global_position)
	armor = drone.armor
	var camera: Camera3D = drone.ship.camera_rig.camera
	_clear_view = drone._trace(camera.global_position, 5).is_empty()


func _process(_delta: float) -> void:
	if not _clear_view or not is_instance_valid(drone):
		hide()
		return
	var camera: Camera3D = drone.ship.camera_rig.camera
	var target: Vector3 = drone.global_position
	if camera.is_position_behind(target):
		hide()
		return
	_point = camera.unproject_position(target)
	if not Rect2(Vector2.ZERO, size).has_point(_point):
		hide()
		return
	var radius: float = _point.distance_to(camera.unproject_position(target + camera.global_basis.x * 2.8))
	_half = Vector2(clampf(radius + 9.0, 42.0, 160.0), clampf(radius * 0.64 + 8.0, 28.0, 96.0))
	show()
	queue_redraw()


func _draw() -> void:
	var tint: Color = RED if locked else Color("ffba66")
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			var corner: Vector2 = _point + _half * Vector2(x, y)
			var bracket: PackedVector2Array = PackedVector2Array([corner - Vector2(15 * x, 0), corner, corner - Vector2(0, 12 * y)])
			draw_polyline(bracket, INK, 5.0, true)
			draw_polyline(bracket, tint, 2.5, true)
	var origin: Vector2 = _point - Vector2(78, _half.y + 38)
	origin.x = clampf(origin.x, 0.0, maxf(0, size.x - 156))
	if origin.y < 0.0:
		origin.y = _point.y + _half.y + 5
	draw_rect(Rect2(origin, Vector2(156, 33)), Color(INK, 0.93))
	var label: String = "已鎖定" if locked else "無人機"
	draw_string(get_theme_default_font(), origin + Vector2(7, 18), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, tint)
	draw_string(get_theme_default_font(), origin + Vector2(64, 18), "%d m" % roundi(distance), HORIZONTAL_ALIGNMENT_RIGHT, 84, 15, Color.WHITE)
	var maximum: int = int(drone.settings.armor)
	var pitch: float = 144.0 / maximum
	for i: int in maximum:
		draw_rect(Rect2(origin + Vector2(7 + pitch * i, 24), Vector2(pitch - 2, 4)), RED if i < armor else Color("445160"))
