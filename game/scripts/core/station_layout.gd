@tool
extends RefCounted
## 暫定飛行測試迷宮。主航線固定，其餘格子從航線長出不相交的支路。

signal next_core_located(target: Vector3i)

const CONFIG: JSON = preload("res://data/station_maze.json")
const DIRECTIONS: Array[Vector3i] = [Vector3i.RIGHT, Vector3i.UP, Vector3i.BACK,
	Vector3i.LEFT, Vector3i.DOWN, Vector3i.FORWARD]

enum Escape { WAITING, RUNNING, SUCCESS, TIMEOUT }
var escape: Escape = Escape.WAITING
var seconds_left: float = 0.0
var core_cells: Array[Vector3i] = []
var collected: Dictionary[Vector3i, bool] = {}

var vent_entry: Vector3i
var vent_exit: Vector3i
var size: Vector3i
var cell_size: float
var route: Array[Vector3i] = []
var paths: Dictionary[Vector3i, Array] = {}


func _init() -> void:
	var data: Dictionary = CONFIG.data
	for coords: Array in data.energy_cores.cells:
		core_cells.append(_cell(coords))
	vent_entry = _cell(data.vent.entry)
	vent_exit = _cell(data.vent.exit)
	size = _cell(data.grid)
	cell_size = data.cell_size
	for coords: Array in data.route:
		var cell: Vector3i = _cell(coords)
		paths[cell] = []
		if not route.is_empty():
			_connect_cells(route.back(), cell)
		route.append(cell)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(data.seed)
	var frontier: Array[Vector3i] = route.duplicate()
	while not frontier.is_empty():
		var index: int = rng.randi_range(0, frontier.size() - 1)
		var start: Vector3i = frontier[index]
		var options: Array[Vector3i] = []
		for direction: Vector3i in DIRECTIONS:
			var target: Vector3i = start + direction
			if inside(target) and not paths.has(target):
				options.append(target)
		if options.is_empty():
			frontier.remove_at(index)
		else:
			var next: Vector3i = options[rng.randi_range(0, options.size() - 1)]
			paths[next] = []
			_connect_cells(start, next)
			frontier.append(next)
	paths[route.front()].append(route[0] + Vector3i.BACK)
	paths[route.back()].append(route[-1] + Vector3i.FORWARD)


func _cell(coords: Array) -> Vector3i:
	return Vector3i(int(coords[0]), int(coords[1]), int(coords[2]))


func _connect_cells(a: Vector3i, b: Vector3i) -> void:
	paths[a].append(b)
	paths[b].append(a)


func collect_core(cell: Vector3i, local_position: Vector3) -> bool:
	if not core_cells.has(cell) or collected.has(cell):
		return false
	if center(cell).distance_to(local_position) > float(CONFIG.data.energy_cores.pickup_radius_m):
		return false
	collected[cell] = true
	if exit_unlocked():
		escape = Escape.RUNNING
		seconds_left = float(CONFIG.data.evacuation.seconds)
	else:
		# 與雷達共用同一條路徑，只在成功回收時通知一次。
		var guide: Array[Vector3i] = next_core_path(cell)
		if not guide.is_empty():
			next_core_located.emit(guide[-1])
	return true


# 依配置順序略過已回收的核心，沿通道找路，包含已開通的捷徑。
func next_core_path(start: Vector3i) -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	if exit_unlocked() or not paths.has(start):
		return result
	var target: Vector3i = start
	for candidate: Vector3i in core_cells:
		if not collected.has(candidate):
			target = candidate
			break
	return _path_to(start, target)


func navigation_path(start: Vector3i) -> Array[Vector3i]:
	if escape == Escape.SUCCESS or not paths.has(start):
		return []
	if exit_unlocked():
		return _path_to(start, route[-1])
	return next_core_path(start)


# 暫定：依投射順序倒推，抵達同格即通過，不消耗信標。索引 -1 代表入口。
func return_index(current: Vector3i, stops: Array[Vector3i], index: int) -> int:
	index = mini(index, stops.size() - 1)
	while index >= 0 and (stops[index] == current or not inside(stops[index])):
		index -= 1
	return index


func return_path(start: Vector3i, stops: Array[Vector3i], index: int, door_open: bool) -> Array[Vector3i]:
	if not inside(start) or exit_unlocked():
		return []
	var target: Vector3i = stops[index] if index >= 0 and index < stops.size() else route.front()
	if not door_open:
		var detour: Array[Vector3i] = _path_to(start, target, true)
		if not detour.is_empty():
			return detour
	# 無繞路時保留通往氣閘的方向，光流只延伸到門前。
	return _path_to(start, target)


func crosses_airlock(a: Vector3i, b: Vector3i) -> bool:
	var i: int = int(CONFIG.data.airlock.route_index)
	return (a == route[i] and b == route[i + 1]) or (b == route[i] and a == route[i + 1])


func _path_to(start: Vector3i, target: Vector3i, avoid_airlock: bool = false) -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	var pending: Array[Vector3i] = [start]
	var previous: Dictionary[Vector3i, Vector3i] = {start: start}
	while not pending.is_empty():
		var current: Vector3i = pending.pop_front()
		if current == target:
			while current != start:
				result.push_front(current)
				current = previous[current]
			result.push_front(start)
			break
		for neighbor: Vector3i in paths[current]:
			if avoid_airlock and crosses_airlock(current, neighbor):
				continue
			if paths.has(neighbor) and not previous.has(neighbor):
				previous[neighbor] = current
				pending.append(neighbor)
	return result


func exit_unlocked() -> bool:
	return not core_cells.is_empty() and collected.size() == core_cells.size()


# 門的局部正 Z 朝向艙內，只接受由內往外通過門框的航跡。
func advance_escape(delta: float, previous: Vector3, current: Vector3, aperture: float) -> void:
	if escape != Escape.RUNNING:
		return
	if previous.z > 0.0 and current.z <= 0.0 and previous.distance_to(current) < cell_size:
		var fraction: float = previous.z / (previous.z - current.z)
		var crossing: Vector3 = previous.lerp(current, fraction)
		if maxf(absf(crossing.x), absf(crossing.y)) < aperture * 0.5 and delta * fraction <= seconds_left:
			seconds_left -= delta * fraction
			escape = Escape.SUCCESS
			return
	seconds_left = maxf(0.0, seconds_left - delta)
	if seconds_left == 0.0:
		escape = Escape.TIMEOUT


func open_vent() -> void:
	if not paths[vent_entry].has(vent_exit):
		_connect_cells(vent_entry, vent_exit)


func inside(cell: Vector3i) -> bool:
	return cell.clamp(Vector3i.ZERO, size - Vector3i.ONE) == cell


func center(cell: Vector3i) -> Vector3:
	return (Vector3(cell) - Vector3(size - Vector3i.ONE) * 0.5) * cell_size
