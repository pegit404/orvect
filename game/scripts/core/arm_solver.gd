extends RefCounted
## 機械臂關節計算：給定工具尖端要到的位置，算出底座轉向與各關節角度。
## 不掛載於節點。手臂在一個垂直平面內彎曲，底座負責水平轉向；工具固定垂直朝下。
## links 依序為：肩→肘、肘→腕、腕→工具、工具→尖端（平面座標，x 往外、y 往上）。


## 把以肩部為原點的位置換成（轉向角、水平距離、高度）。用這三個值補間，手臂會繞著底座轉，不會穿過自己。
static func to_polar(point: Vector3) -> Vector3:
	return Vector3(atan2(-point.z, point.x), Vector2(point.x, point.z).length(), point.y)


static func from_polar(polar: Vector3) -> Vector3:
	return Vector3(polar.y * cos(polar.x), polar.z, -polar.y * sin(polar.x))


## 回傳 [轉向, 肩, 肘, 腕, 工具] 的旋轉角（弧度）。wrist_tilt 是腕段往上抬的角度，用來伸得更遠。
static func solve(polar: Vector3, links: Array[Vector2], wrist_tilt: float) -> Array[float]:
	var goal: Vector2 = Vector2(polar.y, polar.z) - links[2].rotated(wrist_tilt) - links[3]
	var upper: float = links[0].length()
	var lower: float = links[1].length()
	var distance: float = clampf(goal.length(), absf(upper - lower) + 0.01, (upper + lower) * 0.999)
	var corner: float = acos(clampf((upper * upper + distance * distance - lower * lower) / (2.0 * upper * distance), -1.0, 1.0))
	var upper_angle: float = goal.angle() + corner
	var elbow: Vector2 = Vector2.from_angle(upper_angle) * upper
	var lower_angle: float = (goal.normalized() * distance - elbow).angle()
	var shoulder: float = wrapf(upper_angle - links[0].angle(), -PI, PI)
	var fore: float = wrapf(lower_angle - links[1].angle(), -PI, PI)
	return [polar.x, shoulder, fore - shoulder, wrist_tilt - fore, -wrist_tilt]
