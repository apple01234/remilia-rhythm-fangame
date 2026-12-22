extends Node
## 게임 전체에서 공유하는 상태와 세이브/로드.
## 세이브(진행 상황)는 user://save.json, 설정(싱크 보정 등)은 user://settings.cfg에 따로 저장한다.

const SAVE_PATH := "user://save.json"
const SETTINGS_PATH := "user://settings.cfg"
const TIERS := ["Beginner", "Iron", "Bronze", "Silver", "Gold", "Platinum", "Diamond", "Master", "Grand Master"]
const MAX_EQUIPPED := 2

## 이벤트 진행 여부. 알만툴의 스위치에 해당한다.
var flags: Dictionary = {}
## 숫자 변수. 알만툴의 변수에 해당한다.
var vars: Dictionary = {}
var items: Dictionary = {} # 아이템 id -> 개수
var points := 0
var options_owned: Array = []
var options_equipped: Array = []
var tier := 0
var records: Dictionary = {} # 전투 id -> 최고 정확도
var nickname := "" # V-Archive 닉네임 (비면 "신입")
var varchive: Dictionary = {} # 마지막으로 조회한 V-Archive 카드
var map_id := ""
var cell := Vector2i.ZERO
var facing := Vector2i.DOWN
var playtime := 0.0 # 초

# 설정
## 오디오 싱크 보정값(ms). 양수면 노트가 더 늦게 내려온다.
var audio_offset_ms: float = 0.0
var scroll_speed: float = 0.9
var volume: float = 0.8


## 제목 변경 전 버전의 user:// 폴더에서 최초 1회만 복사한다.
## 기존 파일과 이전 폴더는 덮어쓰거나 지우지 않는다.
func _import_old_save() -> void:
	if has_save() or FileAccess.file_exists(SETTINGS_PATH):
		return
	var parent := OS.get_user_data_dir().get_base_dir()
	var sources := ["SCARLET LADDER"]
	for folder in DirAccess.get_directories_at(parent):
		if folder.match("??? SCARLET LADDER"):
			sources.append(folder)
	for folder in sources:
		var found := false
		for path in [SAVE_PATH, SETTINGS_PATH]:
			var old := parent.path_join(folder).path_join(path.get_file())
			if FileAccess.file_exists(old):
				found = true
				var err := DirAccess.copy_absolute(old, ProjectSettings.globalize_path(path))
				if err != OK:
					push_warning("이전 기록을 가져오지 못했습니다. " + error_string(err))
		if found:
			return


func _ready() -> void:
	_import_old_save()
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		audio_offset_ms = cfg.get_value("audio", "offset_ms", 0.0)
		volume = cfg.get_value("audio", "volume", 0.8)
		scroll_speed = cfg.get_value("play", "scroll_speed", 0.9)
	apply_volume()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("audio", "offset_ms", audio_offset_ms)
	cfg.set_value("audio", "volume", volume)
	cfg.set_value("play", "scroll_speed", scroll_speed)
	cfg.save(SETTINGS_PATH)
	apply_volume()


## 필드 BGM(Godot 오디오) 볼륨. 전투는 RhythmPlayfield.volume으로 따로 맞춘다
func apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))


func reset() -> void:
	flags = {}
	vars = {}
	items = {}
	points = 0
	options_owned = []
	options_equipped = []
	tier = 0
	records = {}
	varchive = {}
	map_id = ""
	cell = Vector2i.ZERO
	facing = Vector2i.DOWN
	playtime = 0.0


func flag(id: String) -> bool:
	return flags.get(id, false)


func get_var(id: String) -> int:
	return vars.get(id, 0)


func set_var(id: String, value: int) -> void:
	vars[id] = value


func add_var(id: String, delta: int) -> void:
	vars[id] = get_var(id) + delta


func tier_name() -> String:
	return TIERS[clampi(tier, 0, TIERS.size() - 1)]


func player_name() -> String:
	return nickname if nickname != "" else "신입"


func add_option(id: String) -> void:
	if not id in options_owned:
		options_owned.append(id)


func won(battle_id: String) -> bool:
	return records.has(battle_id)


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> bool:
	var data := {
		"version": 1,
		"flags": flags, "vars": vars, "items": items, "points": points,
		"options_owned": options_owned, "options_equipped": options_equipped,
		"tier": tier, "records": records, "nickname": nickname, "varchive": varchive,
		"map_id": map_id, "cell": [cell.x, cell.y], "facing": [facing.x, facing.y],
		"playtime": playtime,
		"saved_at": Time.get_datetime_string_from_system(false, true),
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t"))
	return true


func load_game() -> bool:
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return false
	reset()
	flags = data.get("flags", {})
	items = _int_values(data.get("items", {}))
	vars = _int_values(data.get("vars", {}))
	points = int(data.get("points", 0))
	options_owned = data.get("options_owned", [])
	options_equipped = data.get("options_equipped", [])
	tier = int(data.get("tier", 0))
	records = data.get("records", {})
	nickname = data.get("nickname", "")
	varchive = data.get("varchive", {})
	map_id = data.get("map_id", "town")
	var c: Array = data.get("cell", [0, 0])
	cell = Vector2i(int(c[0]), int(c[1]))
	var d: Array = data.get("facing", [0, 1])
	facing = Vector2i(int(d[0]), int(d[1]))
	playtime = float(data.get("playtime", 0.0))
	return true


## 세이브 파일 요약 (타이틀 화면용)
func save_summary() -> String:
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return ""
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return "세이브 파일이 손상되었습니다"
	return "%s  |  %s  |  %s" % [TIERS[clampi(int(data.get("tier", 0)), 0, 8)], format_time(float(data.get("playtime", 0))), data.get("saved_at", "")]


static func format_time(sec: float) -> String:
	var s := int(sec)
	return "%d:%02d:%02d" % [s / 3600, s / 60 % 60, s % 60]


static func _int_values(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[k] = int(d[k])
	return out
