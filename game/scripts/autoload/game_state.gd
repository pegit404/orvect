extends Node
## 全域遊戲狀態（自動載入，名稱 GameState）。
## 目前只有航行進度，還沒有存檔、帳號或日期切換。

signal voyage_changed

const VoyageRules := preload("res://scripts/core/voyage_rules.gd")

var rules: VoyageRules = VoyageRules.new()

## 正式航行累計燃料（不含啟航消耗）。
var total_fuel: int = 0
## 今天已經計入距離的燃料。
var counted_today: int = 0


## 完成一個任務。回傳這次實際計入距離的燃料。
func complete_task(task_size: String) -> int:
	var added: int = rules.counted_fuel(task_size, counted_today)
	counted_today += added
	total_fuel += added
	voyage_changed.emit()
	return added


## 進入新的一天：今日計入的燃料歸零。
func start_new_day() -> void:
	counted_today = 0
	voyage_changed.emit()
