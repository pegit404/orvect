extends AcceptDialog
## 暫定 A1.9。掛載於 StarMap，使用 Route、Summary、Chart、Stops、Detail。
## 只供預覽，航點按鈕不修改航行資料。
const AMBER: Color = Color("f6ac46")
@onready var planets: SubViewport = %Planets
var elapsed: float = 0.0
var ship_position: float = 0.0
var start_position: float = 0.0
var last_position: float = -1.0
@onready var chart: Control = %Chart
@onready var stops: HBoxContainer = %Stops
var points: Array
var progress: Dictionary
var selected: int = 0


func _ready() -> void:
	points = GameState.rules.waypoints
	visibility_changed.connect(_update_visibility)
	_update_visibility()
	chart.draw.connect(_draw_map)
	chart.gui_input.connect(_pick)
	chart.resized.connect(chart.queue_redraw)
	GameState.voyage_changed.connect(_refresh)
	var group: ButtonGroup = ButtonGroup.new()
	for index: int in range(points.size()):
		var button: Button = Button.new()
		button.text = points[index].name
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.toggle_mode = true
		button.button_group = group
		button.pressed.connect(_select.bind(index))
		stops.add_child(button)
	_refresh()


func _update_visibility() -> void:
	set_process(visible)
	planets.set_process(visible)
	planets.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible else SubViewport.UPDATE_DISABLED
	if visible:
		elapsed = 0.0
		start_position = floorf(progress.position) if last_position < 0.0 else last_position
		ship_position = start_position
	elif not progress.is_empty():
		last_position = progress.position


func _process(delta: float) -> void:
	elapsed += delta
	ship_position = lerpf(start_position, progress.position, smoothstep(0.0, 1.1, elapsed))
	chart.queue_redraw()


func open_map() -> void:
	_refresh()
	_select(mini(progress.reached, points.size() - 1))
	popup_centered_clamped(Vector2i(1020, 590))
	(stops.get_child(selected) as Button).grab_focus()


func _refresh() -> void:
	progress = GameState.rules.route_progress(GameState.total_fuel)
	var count: int = progress.reached
	var route: String = "航線完成　／　第一幕航點全部抵達"
	if count < points.size():
		route = "%s → %s　　還差 %d 燃料" % [points[count - 1].name, points[count].name, progress.remaining]
	(%Route as Label).text = route
	(%Summary as Label).text = "已抵達 %d / %d 站　　 累計 %d 燃料　　 航行 %d 公里" % [
		count, points.size(), GameState.total_fuel, GameState.rules.distance_km(GameState.total_fuel)]
	_select(selected)


func _select(index: int) -> void:
	selected = index
	var point: Dictionary = points[index]
	var remaining: int = maxi(0, int(point.fuel) - GameState.total_fuel)
	var status: String = "已抵達" if remaining == 0 else ("下一站" if index == progress.reached else "尚未抵達")
	var text: String = "%s　／　%s　　抵達門檻 %d 燃料" % [point.name, status, int(point.fuel)]
	if remaining > 0:
		text += "　　尚需 %d 燃料（%d 公里）" % [remaining, GameState.rules.distance_km(remaining)]
	(%Detail as Label).text = text
	(stops.get_child(index) as Button).button_pressed = true
	chart.queue_redraw()


func _pick(event: InputEvent) -> void:
	if event.is_action_pressed("map_select") and event is InputEventMouseButton:
		var index: int = clampi(floori(event.position.x * points.size() / chart.size.x), 0, points.size() - 1)
		_select(index)
		(stops.get_child(index) as Button).grab_focus()


func _draw_map() -> void:
	var gap: float = chart.size.x / points.size()
	var start: Vector2 = Vector2(gap * 0.5, chart.size.y * 0.5)
	var ship: Vector2 = start + Vector2.RIGHT * gap * ship_position
	chart.draw_rect(Rect2(Vector2.ZERO, chart.size), Color("0b121b"))
	var stars: RandomNumberGenerator = RandomNumberGenerator.new()
	stars.seed = 419
	for i: int in range(135):
		chart.draw_circle(Vector2(stars.randf(), stars.randf()) * chart.size, stars.randf_range(0.4, 1.3), Color("8793a780"))
	chart.draw_line(start, start + Vector2.RIGHT * gap * (points.size() - 1), Color("465262"), 2.0)
	chart.draw_line(start, ship, AMBER, 3.0)
	if progress.reached < points.size():
		var target: Vector2 = start + Vector2.RIGHT * gap * float(progress.reached)
		var pulse: float = fmod(elapsed * 0.55, 1.0)
		for j: int in range(12):
			var fraction: float = maxf(0.0, pulse - j * 0.014)
			chart.draw_circle(ship.lerp(target, fraction), 3.0 - j * 0.2, Color(AMBER, 1.0 - j / 12.0))
	var strip: Vector2 = Vector2(chart.size.x, gap)
	chart.draw_texture_rect(planets.get_texture(), Rect2((chart.size - strip) * 0.5, strip), false)
	for index: int in range(points.size()):
		var center: Vector2 = start + Vector2.RIGHT * gap * index
		if index == selected:
			for arc: int in range(4):
				var angle: float = elapsed * 0.3 + arc * PI * 0.5
				chart.draw_arc(center, gap * 0.34, angle, angle + 0.84, 24, AMBER, 2.0, true)
		var state: String = "已抵達" if index < progress.reached else ("下一站" if index == progress.reached else "未抵達")
		chart.draw_string(chart.get_theme_default_font(), center + Vector2(-gap * 0.5, 78), state, HORIZONTAL_ALIGNMENT_CENTER, gap, 14, AMBER if index <= progress.reached else Color("a2afbe"))
	ship.y -= 71.0
	chart.draw_dashed_line(ship + Vector2(0, 12), ship + Vector2(0, 48), Color(AMBER, 0.55), 1.0, 3.0)
	chart.draw_set_transform(ship)
	chart.draw_line(Vector2(-8, 0), Vector2(-26 + sin(elapsed * 9.0) * 3.0, 0), Color("83d9ff"), 2.0)
	chart.draw_colored_polygon(PackedVector2Array([Vector2(16,0), Vector2(-12,-10), Vector2(-6,0), Vector2(-12,10)]), AMBER)
	chart.draw_set_transform(Vector2.ZERO)
