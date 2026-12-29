extends RefCounted
## 雙砲與中央主砲共用的熱量規則，無需掛載節點。熱量以百分比表示。
var percent: float = 0.0
var locked: bool = false
var _delay: float = 0.0
var _settings: Dictionary


func _init(settings: Dictionary) -> void:
	_settings = settings


func reset() -> void:
	percent = 0.0
	locked = false
	_delay = 0.0


func fired(power: float) -> void:
	if locked:
		return
	var gain: float = _settings.twin
	if power > 0.0:
		gain = lerpf(_settings.cannon_min, _settings.cannon_max, power)
	percent = minf(100.0, percent + gain)
	locked = percent >= 100.0
	_delay = _settings.delay_seconds


func advance(delta: float) -> void:
	var wait: float = minf(_delay, delta)
	_delay -= wait
	percent = maxf(0.0, percent - (delta - wait) * float(_settings.per_second))
	if percent <= float(_settings.unlock_at):
		locked = false
