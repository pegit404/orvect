extends Control
## 掛載在 FlightHud/Radar，無預設子節點，讀取同層 DroneTracker。由飛行場景指定 Ship、BasaltRuin/Maze。
## 迷宮生成的 GeneratedMaze/Airlock、ExitGate 決定通行狀態。動態建立 Maze/LightTrail。

## 從飛行場景的 NavBeacons 讀取已落地信標的 Number（Label3D）。
signal return_notice(key: String)

const Beacons := preload("res://scripts/levels/nav_beacons.gd")
@onready var beacons: Beacons = $"../../NavBeacons"

const Trail := preload("res://scripts/levels/environment/maze_flow.gd")
const GREEN: Color = Color("38ff99")
const Layout := preload("res://scripts/core/station_layout.gd")
const Airlock := preload("res://scripts/levels/environment/maze_airlock.gd")
const CYAN: Color = Color("50eaff")
const VIOLET: Color = Color("d69aff")
const GOLD: Color = Color("ffbf60")
const DIM: Color = Color("7699b2")
const CENTER: Vector2 = Vector2(148, 156)

const Tracker := preload("res://scripts/ui/drone_tracker.gd")
@export var tracker: Tracker
@export var ship: Node3D
@export var maze: Node3D
var visited: Dictionary[Vector3i, bool] = {}
var cell: Vector3i
var nearby: Array[Vector3i] = []
var _layout: Layout
var _door: Airlock
var _exit_gate: Airlock
var _trail: Trail
var _door_open: bool = false
var _exit_open: bool = false
var _escaped: bool = false
var _ship_position: Vector3
var _heading: Vector3
var _exit: Vector3
var _guide: Array[Vector3i] = []
var _last_count: int = -1
var _vent_open: bool = false


var _returning: bool = false
var _return_notice: String = ""
var _stops: Array[Vector3i] = []
var _stop_index: int = -1
var _guide_dirty: bool = false


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("beacon_return") or not (ship as Ship).is_operable():
		return
	if _returning:
		_stop_return()
		return
	if not visible or _layout.exit_unlocked():
		beacons._status("撤離導航中" if _layout.exit_unlocked() else "請先進入迷宮")
		return
	_stops.clear()
	for marker: Node3D in beacons.markers:
		if not marker.get_node("Number").visible:
			break
		_stops.append(_cell_at(maze.to_local(marker.global_position)))
	if _stops.is_empty():
		beacons._status("請先投射信標")
		return
	_returning = true
	_stop_index = _stops.size() - 1
	_guide_dirty = true
	beacons._status("返航中，T 取消")


func _stop_return() -> void:
	if _returning:
		_returning = false
		_return_notice = ""
		return_notice.emit("")
		_stops.clear()
		_guide_dirty = true
		beacons._status()


func _ready() -> void:
	(ship as Ship).flight_reset.connect(_stop_return)
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout = maze.get("layout")
	_door = maze.get_node("GeneratedMaze/Airlock") as Airlock
	_exit_gate = maze.get_node("GeneratedMaze/ExitGate") as Airlock
	_trail = Trail.new()
	_trail.name = "LightTrail"
	maze.add_child(_trail)
	_exit = _layout.center(_layout.route[-1]) + Vector3.FORWARD * _layout.cell_size * 0.5


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(maze) or not is_instance_valid(ship):
		hide()
		if is_instance_valid(_trail):
			_trail.hide()
		set_physics_process(false)
		return
	_ship_position = maze.to_local(ship.global_position)
	var next: Vector3i = _cell_at(_ship_position)
	if not _layout.inside(next):
		_stop_return()
		_trail.hide()
		hide()
		return
	if _returning:
		if _layout.exit_unlocked():
			_stop_return()
		else:
			if beacons.markers.size() < _stops.size():
				_stops.resize(beacons.markers.size())
			var index: int = _layout.return_index(next, _stops, _stop_index)
			if index != _stop_index:
				_stop_index = index
				_guide_dirty = true
			if index < 0 and next == _layout.route.front():
				_stop_return()
				beacons._status("已抵達入口")
				return_notice.emit("return_entry")
	var vent_open: bool = _layout.paths[_layout.vent_entry].has(_layout.vent_exit)
	var door_open: bool = _door.state == Airlock.State.OPEN
	var exit_open: bool = _exit_gate.state == Airlock.State.OPEN
	var escaped: bool = _layout.escape == Layout.Escape.SUCCESS
	if (_guide_dirty or not visible or next != cell or _last_count != _layout.collected.size() or vent_open != _vent_open
			or door_open != _door_open or exit_open != _exit_open or escaped != _escaped):
		_door_open = door_open
		_exit_open = exit_open
		_escaped = escaped
		_last_count = _layout.collected.size()
		_vent_open = vent_open
		_guide_dirty = false
		_guide = _layout.return_path(next, _stops, _stop_index, door_open) if _returning else _layout.navigation_path(next)
		var lit: Array[Vector3i] = []
		var blocked_step: Vector3i = Vector3i.ZERO
		for point: Vector3i in _guide:
			if not lit.is_empty() and not connected(lit[-1], point):
				blocked_step = point - lit[-1]
				break
			lit.append(point)
		_trail.refresh(_layout, lit, exit_open, blocked_step, _returning)
	if _returning:
		# 在門前直接啟動返航時，只播報氣閘提示。
		var blocked: bool = _guide.size() > 1 and not connected(next, _guide[1])
		if blocked and _door.state == Airlock.State.LOCKED and _return_notice != "return_gate":
			_return_notice = "return_gate"
			return_notice.emit(_return_notice)
		elif not blocked and _return_notice.is_empty():
			_return_notice = "return_start"
			return_notice.emit(_return_notice)
		elif _return_notice == "return_gate" and (not blocked or _door.state != Airlock.State.LOCKED):
			_return_notice = "moving"
			return_notice.emit("")
	if not visible or next != cell:
		cell = next
		visited[cell] = true
		nearby.clear()
		for y: int in range(-1, 2):
			for z: int in range(-1, 2):
				for x: int in range(-1, 2):
					var neighbor: Vector3i = cell + Vector3i(x, y, z)
					if _layout.inside(neighbor):
						nearby.append(neighbor)
		show()
	_heading = maze.global_basis.inverse() * -ship.global_basis.z
	queue_redraw()


func connected(a: Vector3i, b: Vector3i) -> bool:
	if not _layout.paths[a].has(b):
		return false
	return not _layout.crosses_airlock(a, b) or _door.state == Airlock.State.OPEN


func _project(v: Vector3) -> Vector2:
	return Vector2(48 * v.x - 26 * v.z, 9 * v.x + 17 * v.z - 64 * v.y)


func _point(c: Vector3i) -> Vector2:
	return CENTER + _project(Vector3(c - cell))


func _text(at: Vector2, value: String, tint: Color, font_size: int = 15) -> void:
	draw_string(get_theme_default_font(), at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)


func _draw() -> void:
	if not is_instance_valid(_door):
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.012, 0.043, 0.075, 0.91))
	draw_rect(Rect2(Vector2.ZERO, size), Color(CYAN, 0.35), false, 1.0)
	draw_rect(Rect2(0, 0, 4, 36), CYAN)
	_text(Vector2(14, 24), "近域雷達", CYAN, 17)
	_text(Vector2(117, 24), "第 %d 層" % (cell.y + 1), Color.WHITE)
	_text(Vector2(202, 24), "探索 %02d/%d" % [visited.size(), _layout.paths.size()], DIM, 14)
	for y: float in [36.0, 276.0]:
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(CYAN, 0.3))
	for y: int in range(-1, 2):
		var floor_number: int = cell.y + y + 1
		if floor_number > 0 and floor_number <= _layout.size.y:
			_text(Vector2(251, CENTER.y - 64 * y + 5), "%d 層" % floor_number, CYAN if y == 0 else DIM, 13)
	# 三層投影共用迷宮局部座標。暗色格線表示範圍，只有實線代表相通。
	for c: Vector3i in nearby:
		var p: Vector2 = _point(c)
		var outline: PackedVector2Array = PackedVector2Array()
		for corner: Vector2 in [Vector2(-1,-1), Vector2(1,-1), Vector2(1,1), Vector2(-1,1), Vector2(-1,-1)]:
			outline.append(p + _project(Vector3(corner.x, 0, corner.y) * 0.5))
		draw_polyline(outline, Color(DIM, 0.22 if c.y == cell.y else 0.10), 1.0, true)
		for n: Vector3i in _layout.paths[c]:
			if n not in nearby:
				continue
			var d: Vector3i = n - c
			if d.x + d.y + d.z < 0:
				continue
			var q: Vector2 = _point(n)
			if not connected(c, n):
				draw_rect(Rect2((p + q) * 0.5 - Vector2(5, 3), Vector2(10, 6)), GOLD)
				continue
			var tint: Color = CYAN if visited.has(c) and visited.has(n) else DIM
			if c.y != cell.y and n.y != cell.y:
				tint.a = 0.55
			draw_line(p, q, Color(tint, 0.12), 6.0, true)
			draw_line(p, q, tint, 2.0, true)
	var trail_color: Color = GREEN if _returning or _layout.exit_unlocked() else VIOLET
	for i: int in range(1, _guide.size()):
		var a: Vector3i = _guide[i - 1]
		var b: Vector3i = _guide[i]
		if b not in nearby or not connected(a, b):
			break
		draw_line(_point(a), _point(b), trail_color, 3.0, true)
		if i == 1:
			_arrow(_point(a).lerp(_point(b), 0.5), _point(b) - _point(a), trail_color)
	for c: Vector3i in nearby:
		var p: Vector2 = _point(c)
		draw_circle(p, 5, Color("082136"))
		if visited.has(c):
			draw_circle(p, 4, CYAN)
		else:
			draw_circle(p, 4, DIM, false, 1.4, true)
		if c in _layout.core_cells and not _layout.collected.has(c):
			draw_colored_polygon(PackedVector2Array([p + Vector2.UP * 9, p + Vector2.RIGHT * 7,
				p + Vector2.DOWN * 9, p + Vector2.LEFT * 7]), VIOLET)
		if c == _layout.route[-1]:
			draw_circle(p, 8, GOLD, false, 2.0, true)
	_text(Vector2(14, 332), "能量核心 %d/%d" % [_layout.collected.size(), _layout.core_cells.size()], VIOLET)
	if _layout.exit_unlocked():
		_text(Vector2(146, 332), "撤離門已解鎖", CYAN)
	elif _returning and _guide.size() > 1 and not connected(cell, _guide[1]):
		var hint: String = "氣閘開啟中" if _door.state == Airlock.State.OPENING else "射擊氣閘接點"
		_text(Vector2(117, 332), "返航 · " + hint, GOLD, 14)
	elif _returning:
		var destination: String = "信標 %02d" % (_stop_index + 1) if _stop_index >= 0 else "入口"
		_text(Vector2(117, 332), "返航 → %s · T 取消" % destination, GREEN, 14)
	elif not _guide.is_empty():
		var target: Vector3i = _guide[-1]
		var distance: float = _ship_position.distance_to(_layout.center(target))
		_text(Vector2(117, 332), "下一枚 %d 層 · 直線 %d m" % [target.y + 1, roundi(distance)], VIOLET, 14)
		if target in nearby:
			draw_circle(_point(target), 12, VIOLET, false, 1.5, true)
	else:
		_text(Vector2(146, 332), "靠近紫色核心回收", VIOLET)
	var delta_exit: Vector3 = _exit - _ship_position
	var arrow: Vector2 = _project(_heading)
	var pos: Vector2 = CENTER + _project((_ship_position - _layout.center(cell)) / _layout.cell_size)
	_draw_beacons(pos)
	draw_circle(pos, 13, Color(CYAN, 0.18))
	_arrow(pos, arrow, Color.WHITE)
	if tracker.detected and is_instance_valid(tracker.drone):
		var local: Vector3 = maze.to_local(tracker.drone.global_position)
		var point: Vector2 = CENTER + _project((local - _layout.center(cell)) / _layout.cell_size)
		# 接近時保留白色艦首箭頭，以紅圈區分同格的敵機。
		if point.distance_to(pos) < 12.0:
			draw_circle(point, 10, Tracker.RED, false, 2.5, true)
		else:
			draw_circle(point, 9, Color(Tracker.RED, 0.28))
			draw_circle(point, 6, Tracker.INK)
			draw_circle(point, 4.5, Tracker.RED)
	var vertical: int = _layout.route[-1].y - cell.y
	var floor_hint: String = "同層" if vertical == 0 else ("上層" if vertical > 0 else "下層")
	_arrow(Vector2(20, 296), _project(Vector3(delta_exit.x, 0, delta_exit.z)), GOLD)
	_text(Vector2(38, 301), "出口 %d m · %s" % [roundi(delta_exit.length()), floor_hint], GOLD, 14)
	draw_circle(Vector2(177, 296), 4, CYAN)
	_text(Vector2(186, 301), "已探", CYAN, 13)
	draw_circle(Vector2(237, 296), 4, DIM, false, 1.4, true)
	_text(Vector2(246, 301), "未知", DIM, 13)


func _cell_at(local: Vector3) -> Vector3i:
	return Vector3i((local / _layout.cell_size + Vector3(_layout.size) * 0.5).floor())


func _beacon_points() -> Dictionary[String, Vector2]:
	var points: Dictionary[String, Vector2] = {}
	if not visible:
		return points
	for marker: Node3D in beacons.markers:
		var number: Label3D = marker.get_node("Number")
		var local: Vector3 = maze.to_local(marker.global_position)
		if number.visible and _cell_at(local) in nearby:
			points[number.text] = CENTER + _project((local - _layout.center(cell)) / _layout.cell_size)
	return points


func _draw_beacons(ship_point: Vector2) -> void:
	var points: Dictionary[String, Vector2] = _beacon_points()
	var occupied: Array[Rect2] = [Rect2(ship_point - Vector2(12, 12), Vector2(24, 24))]
	if points.is_empty():
		return
	# 保留信標落點及導航線，避免編號遮住下一步方向。
	for anchor: Vector2 in points.values():
		occupied.append(Rect2(anchor - Vector2(4, 4), Vector2(8, 8)))
	for i: int in range(1, _guide.size()):
		if _guide[i] not in nearby or not connected(_guide[i - 1], _guide[i]):
			break
		var start: Vector2 = _point(_guide[i - 1])
		var end: Vector2 = _point(_guide[i])
		occupied.append(Rect2(start, end - start).abs().grow(4))
	var area: Rect2 = Rect2(6, 38, 240, 236)
	for number: String in points:
		var point: Vector2 = points[number]
		draw_circle(point, 3, GREEN)
		# 同一面牆可放多枚，從錨點附近找出最近的空位。
		var best: Vector2 = Vector2.ZERO
		var distance: float = INF
		for y: int in range(0, 11):
			for x: int in range(0, 9):
				var slot: Rect2 = Rect2(area.position + Vector2(x * 27, y * 21), Vector2(24, 18))
				var d: float = slot.get_center().distance_squared_to(point)
				if d >= distance:
					continue
				var free_slot: bool = true
				for used: Rect2 in occupied:
					if slot.intersects(used):
						free_slot = false
						break
				if free_slot:
					best = slot.position
					distance = d
		var badge: Rect2 = Rect2(best, Vector2(24, 18))
		occupied.append(badge)
		draw_line(point, badge.get_center(), GREEN, 1.0, true)
		draw_rect(badge, Color("062820"))
		draw_rect(badge, GREEN, false, 1.0)
		_text(best + Vector2(4, 14), number, GREEN, 13)


func _arrow(p: Vector2, direction: Vector2, tint: Color) -> void:
	if direction.is_zero_approx():
		draw_circle(p, 4, tint)
		return
	var tip: Vector2 = direction.normalized()
	var side: Vector2 = tip.orthogonal() * 6
	draw_colored_polygon(PackedVector2Array([p + tip * 11, p - tip * 7 + side, p - tip * 3, p - tip * 7 - side]), tint)
