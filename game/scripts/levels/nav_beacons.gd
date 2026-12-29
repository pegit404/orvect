extends Node3D
## 飛行場景 NavBeacons（Node3D），需同層 Ship、FlightHud/Root/Crosshair 與 FlightHud/Root/Status/Rows/BeaconInfo。
## 信標隨本次飛行保留，重生不清除，離開場景一併釋放。

const CONFIG: JSON = preload("res://data/station_maze.json")
const MARKER: PackedScene = preload("res://scenes/levels/nav_beacon.tscn")

@onready var ship: Ship = $"../Ship"
@onready var crosshair: Control = $"../FlightHud/Root/Crosshair"
@onready var info: Label = $"../FlightHud/Root/Status/Rows/BeaconInfo"

var settings: Dictionary = CONFIG.data.beacons
var capacity: int = int(settings.capacity)
var markers: Array[Node3D] = []
var _deploy: bool = false
var _recall: bool = false
var _notice_left: float = 0.0


func _ready() -> void:
	_status()


func _unhandled_input(event: InputEvent) -> void:
	if not ship.is_operable():
		return
	if event.is_action_pressed("beacon_deploy"):
		_deploy = true
	elif event.is_action_pressed("beacon_recall"):
		_recall = true


func _physics_process(delta: float) -> void:
	if _notice_left > 0.0:
		_notice_left -= delta
		if _notice_left <= 0.0:
			_status()
	if ship.is_operable():
		if _recall:
			if markers.is_empty():
				_status("沒有可回收的信標")
			else:
				var last: Node3D = markers.pop_back()
				last.queue_free()
				_status("已回收 %02d" % (markers.size() + 1))
		elif _deploy:
			_launch()
	_recall = false
	_deploy = false


func _launch() -> void:
	if markers.size() >= capacity:
		_status("已用完，按 R 回收")
		return
	var camera: Camera3D = ship.camera_rig.camera
	var aim: Vector2 = crosshair.get_global_rect().get_center()
	var origin: Vector3 = camera.project_ray_origin(aim)
	var reach: float = settings.range_m
	var end: Vector3 = origin + camera.project_ray_normal(aim) * (reach + origin.distance_to(ship.global_position))
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	# 排除星艦本身，先找準星落點，再從星艦檢查轉角遮擋。
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, end, 5)
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty() or not (hit.collider as Node).is_in_group(&"maze_walls"):
		_status("請瞄準迷宮牆面")
		return
	if hit.collider.is_in_group(&"breakable_grid") or hit.collider.is_in_group(&"airlock"):
		_status("請改標記固定門框")
		return
	var point: Vector3 = hit.position
	var normal: Vector3 = hit.normal
	var source: Vector3 = ship.global_position
	if source.distance_to(point) > reach:
		_status("超出射程 %d 公尺" % int(reach))
		return
	query.from = source
	query.to = point + normal * 0.05
	if not space.intersect_ray(query).is_empty():
		_status("發射路徑受阻")
		return
	for marker: Node3D in markers:
		if marker.global_position.distance_to(point) < float(settings.spacing_m):
			_status("這裡已有信標")
			return
	var marker: Node3D = MARKER.instantiate() as Node3D
	add_child(marker)
	markers.append(marker)
	marker.global_position = point + normal * 0.32
	var number: String = "%02d" % markers.size()
	(marker.get_node("Number") as Label3D).text = number
	# 錨點立即保留，光點飛抵後才展開編號。
	var flare: MeshInstance3D = marker.get_node("Flare")
	flare.global_position = source + ship.global_basis.y * 0.35
	var flight: Tween = marker.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	flight.tween_property(flare, "position", Vector3.ZERO, source.distance_to(point) / float(settings.speed))
	flight.tween_callback(flare.hide)
	flight.tween_callback(marker.get_node("Ring").show)
	flight.tween_callback(marker.get_node("Number").show)
	_status("已標記 %s" % number)


func _status(notice: String = "") -> void:
	_notice_left = float(settings.notice_seconds) if not notice.is_empty() else 0.0
	var hint: String = "G 投射  R 回收  T 返航" if notice.is_empty() else notice
	info.text = "信標  %d / %d　　%s" % [capacity - markers.size(), capacity, hint]
