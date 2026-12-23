extends RefCounted
## 序章修復規則：哪些部位可以修、AI 核心必須最先喚醒、是否全部完成。
## 不掛載於節點。資料來自 res://data/prologue.json。
## 依設計文件：AI 核心優先，其餘四個系統順序自由。
## 維修材料：完成任務依大小取得，每日有上限；各部位需求不同（數值暫定）。

const DATA_PATH: String = "res://data/prologue.json"

## 每個部位：{"id", "name", "stage"}。
var parts: Array = []
var first_part_id: String = ""
## 喚醒時依序顯示的字幕：先是系統播報（只有字幕），最後一句是問候。
var wake_lines: Array[String] = []
var line_seconds: float = 0.0
## 各部位需要的材料；沒有列出的部位（AI 核心）不需要。
var repair_materials: Dictionary = {}
## 完成一項任務依大小取得的材料。
var materials_by_task_size: Dictionary = {}
var daily_material_cap: int = 0
## 船體修復演出的時間、位置與字幕（只影響畫面）。
var hull_repair: Dictionary = {}


func _init(path: String = DATA_PATH) -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		push_error("無法讀取序章資料：%s" % path)
		return
	parts = data["parts"]
	repair_materials = data["repair_materials"]
	materials_by_task_size = data["materials_by_task_size"]
	daily_material_cap = int(data["daily_material_cap"])
	hull_repair = data["hull_repair"]
	first_part_id = str(data["first_part"])
	for line: Variant in data["system_lines"]:
		wake_lines.append(str(line))
	wake_lines.append(str(data["greeting"]))
	line_seconds = float(data["line_seconds"])


func is_known(part_id: String) -> bool:
	for part: Dictionary in parts:
		if str(part["id"]) == part_id:
			return true
	return false


func part_name(part_id: String) -> String:
	for part: Dictionary in parts:
		if str(part["id"]) == part_id:
			return str(part["name"])
	return ""


## 第幾句是問候。只有這一句會有語音，其餘系統播報只顯示字幕。
func is_greeting(line_index: int) -> bool:
	return line_index == wake_lines.size() - 1


## AI 核心是否已喚醒。
func is_awake(repaired: Array) -> bool:
	return repaired.has(first_part_id)


## 這個部位現在能不能修：必須是已知部位、還沒修過；AI 核心以外的部位要等 AI 核心喚醒後才能修。
func can_repair(part_id: String, repaired: Array) -> bool:
	if not is_known(part_id) or repaired.has(part_id):
		return false
	return part_id == first_part_id or is_awake(repaired)


## 存檔裡的修復紀錄是否合理：只有已知部位、沒有重複，而且有其他部位時一定包含 AI 核心。
func is_valid_record(repaired: Array) -> bool:
	var seen: Array[String] = []
	for entry: Variant in repaired:
		if typeof(entry) != TYPE_STRING or not is_known(entry) or seen.has(entry):
			return false
		seen.append(entry)
	return seen.is_empty() or seen.has(first_part_id)


func all_repaired(repaired: Array) -> bool:
	for part: Dictionary in parts:
		if not repaired.has(str(part["id"])):
			return false
	return true


func material_cost(part_id: String) -> int:
	return maxi(0, int(repair_materials.get(part_id, 0)))


## 完成一項任務實際取得的材料。earned_today：今天已取得的量，達每日上限後為 0。
func earned_materials(task_size: String, earned_today: int) -> int:
	var amount: int = int(materials_by_task_size.get(task_size, 0))
	return mini(amount, maxi(daily_material_cap - earned_today, 0))
