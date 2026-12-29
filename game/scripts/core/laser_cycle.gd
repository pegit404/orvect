@tool
extends RefCounted
## 暫定飛行測試電網。預警包含在關閉時間內。

enum Phase { ACTIVE, SAFE, WARNING }

const CONFIG: JSON = preload("res://data/station_maze.json")
var settings: Dictionary = CONFIG.data.laser
var damage: float = settings.damage
var hit_cooldown: float = settings.hit_cooldown
var elapsed: float = 0.0
var phase: Phase


func _init(offset: float = 0.0) -> void:
	advance(offset)


func advance(delta: float) -> void:
	var active: float = settings.active_duration
	var period: float = active + float(settings.inactive_duration)
	elapsed = fposmod(elapsed + delta, period)
	if elapsed < active:
		phase = Phase.ACTIVE
	elif elapsed >= period - float(settings.warning_duration):
		phase = Phase.WARNING
	else:
		phase = Phase.SAFE
