extends Node
## 게임 전체에서 공유하는 상태와 세이브/로드.
## 세이브(진행 상황)는 user://save.json, 설정(싱크 보정·ASIO·레인 설정 등)은 user://settings.cfg에 따로 저장한다.

signal post_fx_changed
signal key_preset_changed

const SAVE_PATH := "user://save.json"
const SETTINGS_PATH := "user://settings.cfg"
const TIERS := ["Beginner", "Iron", "Bronze", "Silver", "Gold", "Platinum", "Diamond", "Master", "Grand Master"]
const MAX_EQUIPPED := 2
const AUDIO_MODES := ["자동 (기본)", "WASAPI (저지연)", "ASIO (초저지연)"]
const DSP_BUFFERS := [32, 64, 128, 256, 512]
const POLLING_RATES := [1000, 2000, 4000, 8000]
const FPS_LIMITS := [60, 120, 144, 165, 240, 360, 0]
const RESOLUTIONS := [
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
]
const WINDOW_MODES := ["전체화면", "테두리 없는 창", "창 모드"]
const NOTE_SHAPES := ["바형 (BAR)", "써클 (CIRCLE)"]
const SPEED_SCALE_VER := 2
const SPEED_PX_PER_UNIT := 600.0 / 2722.0 # DJMAX Respect V 정확 공식 (5.444 ≈ 500ms, 6.0 ≈ 453.7ms)
const DEFAULT_DISPLAY_SPEED := 6.0
const POST_FX_MODES := ["표준", "아케이드 CRT", "끄기"]
const POST_FX_CRT := 1
const POST_FX_OFF := 2
const POST_FX_VER := 2
const KEY_PRESET_NAMES := ["D  F  J  K", "A  S  ;  '", "Z  X  .  /", "직접 설정"]
const KEY_PRESET_CUSTOM := 3
const KEY_PRESET_CODES := [
	[KEY_D, KEY_F, KEY_J, KEY_K],
	[KEY_A, KEY_S, KEY_SEMICOLON, KEY_APOSTROPHE],
	[KEY_Z, KEY_X, KEY_PERIOD, KEY_SLASH],
]

signal skin_changed

## 이벤트 진행 여부. 알만툴의 스위치에 해당한다.
var flags: Dictionary = {}
## 숫자 변수. 알만툴의 변수에 해당한다.
var vars: Dictionary = {}
var items: Dictionary = {} # 아이템 id -> 개수
var points := 0
var options_owned: Array = []
var options_equipped: Array = []
var skins_owned: Array = ["char_default", "note_classic"]
var equipped_char_skin := "char_default"
var equipped_note_skin := "note_classic"
var fish_log: Dictionary = {} # 어종 id -> 잡은 마릿수
var tier := 0
var records: Dictionary = {} # 전투 id -> 최고 정확도
var nickname := "" # V-Archive 닉네임 (비면 "신입")
var varchive: Dictionary = {} # 마지막으로 조회한 V-Archive 카드
var map_id := ""
var cell := Vector2i.ZERO
var facing := Vector2i.DOWN
var playtime := 0.0 # 초
## Live2D 캐릭터 교감도 (char_id -> {"level": int, "xp": int})
var live2d_bonds: Dictionary = {}
## 시청한 Live2D 컷씬 id 목록
var cutscenes_seen: Array = []

# Live2D 설정
## 0 = 오리지널 스토리 리그 (Cubism 기본 샘플 캐릭터 제거됨)
var live2d_cast_mode: int = 0
## 대화창 우측 Live2D 스탠딩 버스트업 표시
var live2d_dialogue_bust: bool = true
## 전투 RUSH x5 / 보스 기믹 / 피니시 Live2D 컷인 배너 표시
var live2d_battle_cutin: bool = true
## 사용자 커스텀 Live2D 매핑 (char_id -> .model3.json 경로)
var live2d_custom_map: Dictionary = {}
## 레거시 Live2D 모델 설정 호환용 (기본 remilia)
var live2d_title_model: String = "remilia"

# 리듬게임 설정 (DJMAX Respect V / EZ2ON Reboot:R 필수 옵션)
## 오디오 싱크 보정값(ms). 양수면 노트가 더 늦게 내려온다.
var audio_offset_ms: float = 0.0
## 시각 판정 보정값(ms). 노트 표시 위치만 미세 조정한다.
var visual_offset_ms: float = 0.0
var scroll_speed: float = DEFAULT_DISPLAY_SPEED * SPEED_PX_PER_UNIT # 기본 표시 배속 6.0
var volume: float = 0.8
var keysound_volume: float = 0.50
## 0 = 자동, 1 = WASAPI, 2 = ASIO
var audio_output_mode: int = 0
## 실제 오디오 출력 장치 이름 (빈 문자열이면 시스템 기본 장치)
var audio_device: String = ""
## 오디오 버퍼 길이 (32 / 64 / 128 / 256 / 512)
var dsp_buffer_size: int = 256
## 입력 폴링 레이트 Hz (1000 / 2000 / 4000 / 8000)
var polling_rate_hz: int = 8000
## 최대 주사율 (60 / 120 / 144 / 165 / 240 / 360 / 0=무제한)
var max_fps: int = 240
## 해상도 인덱스 (기본 2 = 1920 x 1080)
var resolution_index: int = 2
## 창 모드 (0 = 전체화면, 1 = 테두리 없는 창, 2 = 창 모드)
var window_mode: int = 0
## 배경 어둡기 (BGA Dim, 0.0 ~ 0.95)
var bga_dim: float = 0.65
## 레인 커버 (SUDDEN+, 0.0 ~ 0.50)
var lane_cover: float = 0.0
## 판정선 높이 보정 (-60 ~ +40 px)
var judge_line_offset: float = 0.0
## 콤보/판정/인디케이터 세로 위치 보정 (px)
var show_combo := true
var show_judge := true
var combo_y_offset: float = 0.0
var judge_y_offset: float = 0.0
var indicator_y_offset: float = 0.0
## 키빔(레인 히트 빛줄기) 표시
var key_beam: bool = true
var auto_play: bool = false
## 노트 모양 (0 = 바형, 1 = 써클)
var note_shape: int = 0
## 구버전 호환 프로퍼티 (텍스트 FAST/SLOW 가이드는 바형 인디케이터로 통합 제거됨)
var show_fast_slow: bool = false
## 바형 판정 인디케이터(FAST/SLOW + Hit Error Bar) 표시
var show_hit_error: bool = true
## 4K 키 배치 프리셋 인덱스 (0~2: 기본 프리셋, 3: 사용자 지정)
var key_preset: int = 0:
	set(value):
		if key_preset != value:
			key_preset = value
			key_preset_changed.emit()
## 사용자 지정 4K 물리 키 코드 4개
var custom_4k_keys: PackedInt32Array = PackedInt32Array([KEY_D, KEY_F, KEY_J, KEY_K])
## 화면 효과 (0=표준, 1=아케이드 CRT, 2=끄기) — 기본값: 아케이드 CRT
var post_fx_mode: int = POST_FX_CRT:
	set(value):
		if post_fx_mode != value:
			post_fx_mode = value
			post_fx_changed.emit()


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
	load_settings()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		audio_offset_ms = cfg.get_value("audio", "offset_ms", 0.0)
		visual_offset_ms = cfg.get_value("audio", "visual_offset_ms", 0.0)
		volume = cfg.get_value("audio", "volume", 0.8)
		keysound_volume = clampf(float(cfg.get_value("audio", "keysound_volume", 0.50)), 0.0, 1.0)
		audio_output_mode = clampi(int(cfg.get_value("audio", "output_mode", 0)), 0, AUDIO_MODES.size() - 1)
		audio_device = String(cfg.get_value("audio", "device", ""))
		var saved_buf := int(cfg.get_value("audio", "dsp_buffer_size", 256))
		dsp_buffer_size = saved_buf if saved_buf in DSP_BUFFERS else 256
		var saved_poll := int(cfg.get_value("input", "polling_rate_hz", 8000))
		polling_rate_hz = saved_poll if saved_poll in POLLING_RATES else 8000
		var saved_fps := int(cfg.get_value("display", "max_fps", 240))
		max_fps = saved_fps if saved_fps in FPS_LIMITS else 240
		resolution_index = clampi(int(cfg.get_value("display", "resolution_index", 2)), 0, RESOLUTIONS.size() - 1)
		window_mode = clampi(int(cfg.get_value("display", "window_mode", 0)), 0, WINDOW_MODES.size() - 1)
		var speed_ver := int(cfg.get_value("play", "speed_scale_ver", 1))
		if speed_ver < SPEED_SCALE_VER:
			scroll_speed = DEFAULT_DISPLAY_SPEED * SPEED_PX_PER_UNIT
		else:
			scroll_speed = clampf(float(cfg.get_value("play", "scroll_speed", DEFAULT_DISPLAY_SPEED * SPEED_PX_PER_UNIT)), SPEED_PX_PER_UNIT, 12.0 * SPEED_PX_PER_UNIT)
		bga_dim = clampf(float(cfg.get_value("play", "bga_dim", 0.65)), 0.0, 0.95)
		lane_cover = clampf(float(cfg.get_value("play", "lane_cover", 0.0)), 0.0, 0.50)
		judge_line_offset = clampf(float(cfg.get_value("play", "judge_line_offset", 0.0)), -60.0, 40.0)
		show_combo = bool(cfg.get_value("play", "show_combo", true))
		show_judge = bool(cfg.get_value("play", "show_judge", true))
		combo_y_offset = clampf(float(cfg.get_value("play", "combo_y_offset", 0.0)), -120.0, 200.0)
		judge_y_offset = clampf(float(cfg.get_value("play", "judge_y_offset", 0.0)), -200.0, 140.0)
		indicator_y_offset = clampf(float(cfg.get_value("play", "indicator_y_offset", 0.0)), -160.0, 400.0)
		key_beam = bool(cfg.get_value("play", "key_beam", true))
		auto_play = bool(cfg.get_value("play", "auto_play", false))
		note_shape = clampi(int(cfg.get_value("play", "note_shape", 0)), 0, NOTE_SHAPES.size() - 1)
		show_fast_slow = false
		show_hit_error = bool(cfg.get_value("play", "show_hit_error", true))
		key_preset = clampi(int(cfg.get_value("play", "key_preset", 0)), 0, KEY_PRESET_NAMES.size() - 1)
		var saved_keys = cfg.get_value("play", "custom_4k_keys", [])
		if typeof(saved_keys) == TYPE_ARRAY and saved_keys.size() == 4:
			custom_4k_keys = PackedInt32Array([int(saved_keys[0]), int(saved_keys[1]), int(saved_keys[2]), int(saved_keys[3])])
		var fx_ver := int(cfg.get_value("play", "post_fx_ver", 1))
		if fx_ver < POST_FX_VER:
			post_fx_mode = POST_FX_CRT
		else:
			post_fx_mode = clampi(int(cfg.get_value("play", "post_fx_mode", POST_FX_CRT)), 0, POST_FX_MODES.size() - 1)
		live2d_cast_mode = 0
		live2d_dialogue_bust = bool(cfg.get_value("live2d", "dialogue_bust", true))
		live2d_battle_cutin = bool(cfg.get_value("live2d", "battle_cutin", true))
		var tm := String(cfg.get_value("live2d", "title_model", "remilia")).strip_edges()
		if tm.is_empty() or tm in ["mao", "hiyori", "natori", "rice"]:
			tm = "remilia"
		live2d_title_model = tm
	apply_volume()
	apply_audio_device()
	apply_fps()
	apply_display()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("audio", "offset_ms", audio_offset_ms)
	cfg.set_value("audio", "visual_offset_ms", visual_offset_ms)
	cfg.set_value("audio", "volume", volume)
	cfg.set_value("audio", "keysound_volume", keysound_volume)
	cfg.set_value("audio", "output_mode", audio_output_mode)
	cfg.set_value("audio", "device", audio_device)
	cfg.set_value("audio", "dsp_buffer_size", dsp_buffer_size)
	cfg.set_value("input", "polling_rate_hz", polling_rate_hz)
	cfg.set_value("display", "max_fps", max_fps)
	cfg.set_value("display", "resolution_index", resolution_index)
	cfg.set_value("display", "window_mode", window_mode)
	cfg.set_value("play", "speed_scale_ver", SPEED_SCALE_VER)
	cfg.set_value("play", "scroll_speed", scroll_speed)
	cfg.set_value("play", "bga_dim", bga_dim)
	cfg.set_value("play", "lane_cover", lane_cover)
	cfg.set_value("play", "judge_line_offset", judge_line_offset)
	cfg.set_value("play", "show_combo", show_combo)
	cfg.set_value("play", "show_judge", show_judge)
	cfg.set_value("play", "combo_y_offset", combo_y_offset)
	cfg.set_value("play", "judge_y_offset", judge_y_offset)
	cfg.set_value("play", "indicator_y_offset", indicator_y_offset)
	cfg.set_value("play", "key_beam", key_beam)
	cfg.set_value("play", "auto_play", auto_play)
	cfg.set_value("play", "note_shape", note_shape)
	cfg.set_value("play", "show_fast_slow", false)
	cfg.set_value("play", "show_hit_error", show_hit_error)
	cfg.set_value("play", "key_preset", key_preset)
	cfg.set_value("play", "custom_4k_keys", Array(custom_4k_keys))
	cfg.set_value("play", "post_fx_ver", POST_FX_VER)
	cfg.set_value("play", "post_fx_mode", post_fx_mode)
	cfg.set_value("live2d", "cast_mode", live2d_cast_mode)
	cfg.set_value("live2d", "dialogue_bust", live2d_dialogue_bust)
	cfg.set_value("live2d", "battle_cutin", live2d_battle_cutin)
	cfg.set_value("live2d", "title_model", live2d_title_model)
	cfg.save(SETTINGS_PATH)
	apply_volume()
	apply_audio_device()
	apply_fps()
	apply_display()


func apply_fps() -> void:
	Engine.max_fps = max_fps
	if DisplayServer.get_name() != "headless":
		var mode := DisplayServer.VSYNC_ENABLED if max_fps == 60 else DisplayServer.VSYNC_DISABLED
		DisplayServer.window_set_vsync_mode(mode)


func apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var target_size: Vector2i = RESOLUTIONS[clampi(resolution_index, 0, RESOLUTIONS.size() - 1)]
	match window_mode:
		0:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		1:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			var screen_rect := DisplayServer.screen_get_usable_rect()
			DisplayServer.window_set_size(target_size)
			DisplayServer.window_set_position(screen_rect.position + (screen_rect.size - target_size) / 2)
		_:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(target_size)
			var s_rect := DisplayServer.screen_get_usable_rect()
			DisplayServer.window_set_position(s_rect.position + (s_rect.size - target_size) / 2)


func apply_audio_device() -> void:
	var target := "Default" if audio_device.is_empty() else audio_device
	var list := AudioServer.get_output_device_list()
	if target in list:
		AudioServer.output_device = target
	elif "Default" in list:
		AudioServer.output_device = "Default"


static func key_short_name(code: int) -> String:
	if code > 32 and code < 127:
		return char(code).to_upper()
	var s := OS.get_keycode_string(code as Key)
	return s if not s.is_empty() else "?"


func set_custom_4k_keys(codes: PackedInt32Array) -> void:
	if codes.size() != 4:
		return
	custom_4k_keys = codes.duplicate()
	var changed := key_preset != KEY_PRESET_CUSTOM
	key_preset = KEY_PRESET_CUSTOM
	if not changed:
		key_preset_changed.emit()


## 표시 배속(1.0 ~ 12.0)을 정확히 0.1(1칸) 단위로 조정한다 (DJMAX Respect V 정확 공식: 600 / 2722 px/ms)
func display_speed() -> float:
	return snappedf(scroll_speed / SPEED_PX_PER_UNIT, 0.1)


func step_scroll_speed(delta_steps: int) -> float:
	var tenths := clampi(roundi(display_speed() * 10.0) + delta_steps, 10, 120)
	scroll_speed = (float(tenths) / 10.0) * SPEED_PX_PER_UNIT
	return float(tenths) / 10.0


func active_4k_keys() -> PackedInt32Array:
	if key_preset == KEY_PRESET_CUSTOM and custom_4k_keys.size() == 4:
		return custom_4k_keys.duplicate()
	var arr: Array = KEY_PRESET_CODES[clampi(key_preset, 0, KEY_PRESET_CODES.size() - 1)]
	return PackedInt32Array(arr)


## 지금 고른 4K 배치의 키 이름. 왼쪽 레인부터 네 개
func active_4k_key_names() -> PackedStringArray:
	if key_preset == KEY_PRESET_CUSTOM and custom_4k_keys.size() == 4:
		var out := PackedStringArray()
		for c in custom_4k_keys:
			out.append(key_short_name(c))
		return out
	return KEY_PRESET_NAMES[clampi(key_preset, 0, KEY_PRESET_CODES.size() - 1)].split("  ")


func active_4k_display() -> String:
	return "  ".join(active_4k_key_names())


func add_skin(id: String) -> void:
	if not id in skins_owned:
		skins_owned.append(id)


func equip_skin(id: String, is_note := false) -> void:
	if not id in skins_owned:
		return
	if is_note:
		equipped_note_skin = id
	else:
		equipped_char_skin = id
	skin_changed.emit()


func equipped_note_skin_index() -> int:
	match equipped_note_skin:
		"note_scarlet": return 1
		"note_ice": return 2
		"note_gold": return 3
		"note_neon": return 4
		_: return 0


## 대사에 넣을 키 이름: [D] [F] [J] [K]. 마침표나 따옴표 키가 문장부호로 읽히지 않게 괄호로 묶는다
func key_text(names: PackedStringArray) -> String:
	return "[%s]" % "] [".join(names)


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
	skins_owned = ["char_default", "note_classic"]
	equipped_char_skin = "char_default"
	equipped_note_skin = "note_classic"
	fish_log = {}
	tier = 0
	records = {}
	varchive = {}
	map_id = ""
	cell = Vector2i.ZERO
	facing = Vector2i.DOWN
	playtime = 0.0
	live2d_bonds = {}
	cutscenes_seen = []


func mark_cutscene_seen(id: String) -> void:
	if id.is_empty():
		return
	if not id in cutscenes_seen:
		cutscenes_seen.append(id)


func has_seen_cutscene(id: String) -> bool:
	return id in cutscenes_seen


func get_bond(char_id: String) -> Dictionary:
	var raw = live2d_bonds.get(char_id, null)
	var level := 1
	var xp := 0
	if typeof(raw) == TYPE_DICTIONARY:
		level = clampi(int(raw.get("level", 1)), 1, 10)
		xp = maxi(0, int(raw.get("xp", 0)))
	var next_xp := level * 100
	if level >= 10:
		xp = mini(xp, next_xp)
	return {"level": level, "xp": xp, "next_xp": next_xp}


func add_bond_xp(char_id: String, gain_xp: int) -> Dictionary:
	var cur := get_bond(char_id)
	var level := int(cur["level"])
	var xp := int(cur["xp"]) + maxi(0, gain_xp)
	var leveled_up := false
	while level < 10 and xp >= level * 100:
		xp -= level * 100
		level += 1
		leveled_up = true
	var next_xp := level * 100
	if level >= 10:
		xp = mini(xp, next_xp)
	live2d_bonds[char_id] = {"level": level, "xp": xp}
	return {"level": level, "xp": xp, "next_xp": next_xp, "leveled_up": leveled_up}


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


const MEDALS := ["미획득", "AUTO", "CLEAR", "S", "FULL COMBO", "PERFECT"]

func medal(id: String) -> int:
	var old := float(records.get(id, 0))
	var base := 3 if old >= 97 else (2 if old > 0 else int(won(id)))
	return maxi(base, get_var("medal_" + id))


func won(battle_id: String) -> bool:
	return records.has(battle_id)


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> bool:
	var data := {
		"version": 1,
		"flags": flags, "vars": vars, "items": items, "points": points,
		"options_owned": options_owned, "options_equipped": options_equipped,
		"skins_owned": skins_owned, "equipped_char_skin": equipped_char_skin,
		"equipped_note_skin": equipped_note_skin, "fish_log": fish_log,
		"tier": tier, "records": records, "nickname": nickname, "varchive": varchive,
		"map_id": map_id, "cell": [cell.x, cell.y], "facing": [facing.x, facing.y],
		"playtime": playtime,
		"live2d_bonds": live2d_bonds,
		"cutscenes_seen": cutscenes_seen,
		"saved_at": Time.get_datetime_string_from_system(false, true),
	}
	# 쓰기가 끝나기 전까지 이전 세이브를 유지한다.
	var tmp := SAVE_PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	var written := f.store_string(JSON.stringify(data, "\t"))
	f.flush()
	var ok := written and f.get_error() == OK
	f.close()
	if ok and DirAccess.rename_absolute(tmp, SAVE_PATH) == OK:
		return true
	DirAccess.remove_absolute(tmp)
	return false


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
	# 예전 세이브에는 우편 보상으로 포인트만 지급됐다.
	if flag("mail_reward") and not items.has("mail_thanks"):
		items["mail_thanks"] = 1
	vars = _int_values(data.get("vars", {}))
	points = int(data.get("points", 0))
	options_owned = data.get("options_owned", [])
	options_equipped = data.get("options_equipped", [])
	skins_owned = data.get("skins_owned", ["char_default", "note_classic"])
	if not "char_default" in skins_owned:
		skins_owned.append("char_default")
	if not "note_classic" in skins_owned:
		skins_owned.append("note_classic")
	equipped_char_skin = String(data.get("equipped_char_skin", "char_default"))
	equipped_note_skin = String(data.get("equipped_note_skin", "note_classic"))
	fish_log = _int_values(data.get("fish_log", {}))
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
	var raw_bonds = data.get("live2d_bonds", {})
	if typeof(raw_bonds) == TYPE_DICTIONARY:
		for k in raw_bonds.keys():
			var bv = raw_bonds[k]
			if typeof(bv) == TYPE_DICTIONARY:
				live2d_bonds[String(k)] = {
					"level": clampi(int(bv.get("level", 1)), 1, 10),
					"xp": maxi(0, int(bv.get("xp", 0))),
				}
	var raw_seen = data.get("cutscenes_seen", [])
	if typeof(raw_seen) == TYPE_ARRAY:
		for cs in raw_seen:
			var cid := String(cs)
			if not cid.is_empty() and not cid in cutscenes_seen:
				cutscenes_seen.append(cid)
	return true


## 세이브 파일 요약 (타이틀 화면용)
func save_summary() -> String:
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return ""
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return "저장 파일을 읽을 수 없어요."
	return "%s   %s   %s" % [TIERS[clampi(int(data.get("tier", 0)), 0, 8)], format_time(float(data.get("playtime", 0))), data.get("saved_at", "")]


static func format_time(sec: float) -> String:
	var s := int(sec)
	return "%d:%02d:%02d" % [s / 3600, s / 60 % 60, s % 60]


static func _int_values(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[k] = int(d[k])
	return out
