extends RefCounted
## 讀取 res://data/ship_stats.json。只負責提供數值，不依賴場景節點。

const STATS_PATH: String = "res://data/ship_stats.json"

var hull: Dictionary = {}
var boost_energy: Dictionary = {}
var interaction: Dictionary = {}


func _init(path: String = STATS_PATH) -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		push_error("無法讀取星艦數值：%s" % path)
		return
	hull = data["hull"]
	boost_energy = data["boost_energy"]
	interaction = data["interaction"]
