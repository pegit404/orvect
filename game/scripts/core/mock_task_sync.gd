extends RefCounted
## 暫定的單日記憶體服務，不掛節點、無子節點。每次驗收建立新服務。
## 由測試指定結算日與裝置綁定，不實作正式登入、換日或網路傳輸。

const Rules := preload("res://scripts/core/voyage_rules.gd")
var rules: Rules = Rules.new()
var tasks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/mock_sync_tasks.json"))
var settlement_day: String
var _devices: Dictionary[String, String] = {}
var _accounts: Dictionary = {}


func _init(day: String) -> void:
	settlement_day = day


func bind_device(device: String, account: String) -> bool:
	if device.is_empty() or account.is_empty():
		return false
	if _devices.has(device):
		return _devices[device] == account
	_devices[device] = account
	if not _accounts.has(account):
		_accounts[account] = {"day": settlement_day, "fuel": 0, "completed": {}, "version": 0}
	return true


func snapshot(device: String) -> Dictionary:
	if not _devices.has(device):
		return {}
	var record: Dictionary = _accounts[_devices[device]]
	return record.duplicate(true)


## 同一帳號、結算日與任務只結算一次。裝置只送任務識別碼，金額由服務計算。
func submit(device: String, day: String, task_id: String) -> Dictionary:
	if not _devices.has(device) or day != settlement_day or not tasks.has(task_id):
		return {"status": "rejected", "added": 0}
	var record: Dictionary = _accounts[_devices[device]]
	if record.completed.has(task_id):
		return {"status": "duplicate", "added": 0}
	var added: int = rules.counted_fuel(tasks[task_id].size, record.fuel)
	record.completed[task_id] = added
	record.fuel += added
	record.version += 1
	return {"status": "accepted", "added": added}
