extends RefCounted
## 中央主砲蓄力規則，無需掛載節點。
var _settings: Dictionary
var _elapsed: float = 0.0
var active: bool = false


func _init(settings: Dictionary) -> void:
	_settings = settings


func advance(delta: float) -> float:
	if active:
		_elapsed = minf(_elapsed + delta, _settings.charge_seconds)
	return 1.0 if is_equal_approx(_elapsed, _settings.charge_seconds) else _elapsed / float(_settings.charge_seconds)


func release() -> float:
	var minimum: float = _settings.min_seconds
	var power: float = advance(0.0) if _elapsed >= minimum or is_equal_approx(_elapsed, minimum) else 0.0
	cancel()
	return power


func cancel() -> void:
	active = false
	_elapsed = 0.0


func damage(power: float) -> int:
	return 1 + floori(power * (int(_settings.max_damage) - 1))
