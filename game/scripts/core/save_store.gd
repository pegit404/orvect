extends RefCounted
## 存檔讀寫。只處理檔案安全，不知道遊戲規則，也不依賴場景節點。
##
## 寫入順序：先寫暫存檔並讀回確認 → 舊存檔改名為備份 → 暫存檔改名為正式檔。
## 任何一步中斷，都還有一份完整的存檔可以讀。

enum Status {
	EMPTY,      ## 還沒有存檔。
	LOADED,     ## 正常讀取。
	RECOVERED,  ## 正式檔遺失或損壞，已改讀暫存檔或備份。
	LOST,       ## 有存檔但全部損壞，只能重新開始；損壞的檔案會保留。
	BLOCKED,    ## 存檔打不開或來自較新版本。不可覆寫。
}

const VERSION: int = 1

var path: String
var status: Status = Status.EMPTY
## 檢查內容是否合理的函式：func(data: Dictionary) -> bool。
var validator: Callable


func _init(save_path: String, content_validator: Callable) -> void:
	path = save_path
	validator = content_validator


## 讀取存檔內容；沒有可用內容時回傳空字典，原因看 status。
func read() -> Dictionary:
	status = Status.EMPTY
	var damaged: bool = false
	for candidate: String in [path, _temp_path(), _backup_path()]:
		if not FileAccess.file_exists(candidate):
			continue
		var file: FileAccess = FileAccess.open(candidate, FileAccess.READ)
		if file == null:
			status = Status.BLOCKED
			return {}
		var text: String = file.get_as_text()
		file.close()
		var content: Dictionary = _parse(text)
		if int(content.get("version", 0)) > VERSION:
			status = Status.BLOCKED
			return {}
		if not content.is_empty() and bool(validator.call(content)):
			status = Status.LOADED if candidate == path else Status.RECOVERED
			return content
		damaged = true
		# 只有正式檔需要移開，避免下次寫入時把它當成好的備份。
		if candidate == path and not _set_aside():
			status = Status.BLOCKED
			return {}
	if damaged:
		status = Status.LOST
	return {}


## 寫入存檔。成功回傳 true。
func write(content: Dictionary) -> bool:
	if status == Status.BLOCKED:
		return false
	var payload: Dictionary = content.duplicate(true)
	payload["version"] = VERSION
	var text: String = JSON.stringify(payload, "\t")
	var file: FileAccess = FileAccess.open(_temp_path(), FileAccess.WRITE)
	if file == null:
		return false
	var stored: bool = file.store_string(text)
	file.close()
	if not stored or FileAccess.get_file_as_string(_temp_path()) != text:
		return false
	if FileAccess.file_exists(path) and DirAccess.rename_absolute(path, _backup_path()) != OK:
		return false
	return DirAccess.rename_absolute(_temp_path(), path) == OK


func _parse(text: String) -> Dictionary:
	var json: JSON = JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	var content: Dictionary = json.data
	var version: Variant = content.get("version")
	if typeof(version) != TYPE_FLOAT or float(version) < 1.0:
		return {}
	return content


func _set_aside() -> bool:
	var target: String = "%s.damaged-%d.json" % [path.get_basename(), int(Time.get_unix_time_from_system())]
	return DirAccess.rename_absolute(path, target) == OK


func _temp_path() -> String:
	return path.get_basename() + ".tmp.json"


func _backup_path() -> String:
	return path.get_basename() + ".backup.json"
