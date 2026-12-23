extends SceneTree
## 序章修復規則測試：godot --headless --path game --script res://tests/test_prologue_rules.gd

const PrologueRules := preload("res://scripts/core/prologue_rules.gd")

var failures: int = 0


func _init() -> void:
	var rules: PrologueRules = PrologueRules.new()
	_check(rules.parts.size() == 5, "序章共有 5 個部位")
	_check(rules.first_part_id == "ai_core", "AI 核心是第一個部位")
	_check(rules.wake_lines.back() == "艦長，歡迎回來。", "喚醒播報最後一句是「艦長，歡迎回來。」")
	_check(rules.wake_lines.size() == 4, "三句系統播報加一句問候")
	_check(rules.is_greeting(3) and not rules.is_greeting(0) and not rules.is_greeting(2), "只有最後一句是問候")
	_check(rules.can_repair("ai_core", []), "一開始可以喚醒 AI 核心")
	_check(not rules.can_repair("hull", []), "AI 核心喚醒前不能修船體")
	_check(rules.can_repair("hull", ["ai_core"]), "AI 核心喚醒後可以修船體")
	_check(rules.can_repair("weapons", ["ai_core"]), "其餘系統順序自由")
	_check(not rules.can_repair("ai_core", ["ai_core"]), "不能重複修同一個部位")
	_check(not rules.can_repair("warp_drive", ["ai_core"]), "不存在的部位不能修")
	_check(rules.is_valid_record([]), "空的紀錄合理")
	_check(rules.is_valid_record(["ai_core", "hull"]), "包含 AI 核心的紀錄合理")
	_check(not rules.is_valid_record(["hull"]), "沒有 AI 核心卻修了其他部位不合理")
	_check(not rules.is_valid_record(["ai_core", "ai_core"]), "重複的紀錄不合理")
	_check(not rules.is_valid_record(["ai_core", 3]), "非文字的紀錄不合理")
	_check(not rules.all_repaired(["ai_core"]), "只喚醒 AI 核心還沒全部完成")
	_check(rules.all_repaired(["ai_core", "hull", "power", "nav_radar", "weapons"]), "五個部位都修好才算完成")
	_check(rules.material_cost("ai_core") == 0, "喚醒 AI 核心不需要材料")
	var total: int = 0
	for part: Dictionary in rules.parts:
		total += rules.material_cost(str(part["id"]))
	_check(total == 30, "四個系統共需 30 份材料")
	_check(rules.earned_materials("small", 0) == 1 and rules.earned_materials("medium", 0) == 2 and rules.earned_materials("large", 0) == 5, "小／中／大型任務給 1／2／5 份")
	_check(rules.earned_materials("large", 8) == 2, "超過每日上限的部分不給")
	_check(rules.earned_materials("large", 10) == 0, "達每日上限後不再給")
	print("PASS" if failures == 0 else "FAILED: %d" % failures)
	quit(failures)


func _check(condition: bool, label: String) -> void:
	print(("ok   " if condition else "FAIL ") + label)
	if not condition:
		failures += 1
