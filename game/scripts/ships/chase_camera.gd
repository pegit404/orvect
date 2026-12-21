extends Camera3D
## 跟隨星艦的第三人稱攝影機。
## V 切換遠近視角；按住 Alt 用滑鼠自由環視（星艦方向不變），放開後鏡頭回正。

const FlightModel := preload("res://scripts/core/flight_model.gd")

var target: Node3D
var model: FlightModel
var view_index: int = 0
var _look_yaw: float = 0.0
var _look_pitch: float = 0.0


func configure(ship: Node3D, flight_model: FlightModel) -> void:
	target = ship
	model = flight_model
	global_transform = _goal_transform()


func _physics_process(delta: float) -> void:
	if target == null or model == null:
		return
	if not Input.is_action_pressed("free_look"):
		var back: float = clampf(model.free_look_return_speed * delta, 0.0, 1.0)
		_look_yaw = lerpf(_look_yaw, 0.0, back)
		_look_pitch = lerpf(_look_pitch, 0.0, back)
	var follow: float = clampf(model.camera_follow_speed * delta, 0.0, 1.0)
	global_transform = global_transform.interpolate_with(_goal_transform(), follow)


func _unhandled_input(event: InputEvent) -> void:
	if model == null:
		return
	var mouse_captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and mouse_captured and Input.is_action_pressed("free_look"):
		var motion := event as InputEventMouseMotion
		var limit: float = model.free_look_pitch_limit
		_look_yaw -= motion.relative.x * model.mouse_sensitivity
		_look_pitch = clampf(_look_pitch - motion.relative.y * model.mouse_sensitivity, -limit, limit)
	elif event.is_action_pressed("view_toggle"):
		view_index = (view_index + 1) % model.camera_views.size()


func view_name() -> String:
	if model == null:
		return ""
	return str(model.camera_views[view_index]["name"])


## 鏡頭的目標位置：在星艦後上方，環視時繞著星艦轉。
func _goal_transform() -> Transform3D:
	var view: Dictionary = model.camera_views[view_index]
	var orbit := Basis.from_euler(Vector3(_look_pitch, _look_yaw, 0.0))
	var tilt := Basis(Vector3.RIGHT, float(view["tilt"]))
	var offset := Transform3D(orbit * tilt, orbit * Vector3(0.0, float(view["height"]), float(view["distance"])))
	return target.global_transform * offset
