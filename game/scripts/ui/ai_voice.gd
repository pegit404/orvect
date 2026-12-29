extends AudioStreamPlayer
## 由主選單、機庫或飛行場景建立，不需子節點。語音快取只在本機使用。
const DATA: JSON = preload("res://data/ai_voice.json")
const DIRECTORY: String = "user://ai_zira/"


func available() -> bool:
	return FileAccess.file_exists(DIRECTORY + "greeting.wav")


func say(key: String) -> void:
	stop()
	var path: String = DIRECTORY + key + ".wav"
	if not Preferences.voice or Preferences.volume == 0 or not FileAccess.file_exists(path):
		return
	stream = AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(path))
	if stream != null:
		play()
