extends RefCounted
## 雙砲與中央主砲共用的熱量規則，無需掛載節點。熱量以百分比表示。
var percent: float = 0.0
var locked: bool = false
var _lock_duration: float = 0.0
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
	if locked:
		_lock_duration = seconds_until_unlock()


func remaining_ratio() -> float:
	return seconds_until_unlock() / _lock_duration if locked else 0.0


## 包含停火後等待散熱的時間，沿用暫定武器設定。
func seconds_until_unlock() -> float:
	if not locked:
		return 0.0
	return _delay + (percent - float(_settings.unlock_at)) / float(_settings.per_second)


func advance(delta: float) -> void:
	var wait: float = minf(_delay, delta)
	_delay -= wait
	percent = maxf(0.0, percent - (delta - wait) * float(_settings.per_second))
	if percent <= float(_settings.unlock_at):
		locked = false
