extends Node
## 게임 전체에서 공유하는 상태. 세이브/로드는 M3에서 추가한다.

const SETTINGS_PATH := "user://settings.cfg"

## 이벤트 진행 여부 (예: 쓰러뜨린 적). 알만툴의 스위치에 해당한다.
var flags: Dictionary = {}

## 오디오 싱크 보정값(ms). 양수면 노트가 더 늦게 내려온다.
var audio_offset_ms: float = 0.0


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		audio_offset_ms = cfg.get_value("audio", "offset_ms", 0.0)


## 설정(싱크 보정값)은 세이브 파일과 따로 저장한다.
func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("audio", "offset_ms", audio_offset_ms)
	cfg.save(SETTINGS_PATH)
