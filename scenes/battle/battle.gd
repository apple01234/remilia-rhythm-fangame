extends Node2D
## 리듬 전투의 게임 규칙(HP, 룰렛 옵션, 결과창) + DJMAX/EZ2ON 필수 플레이 요소
## (BGA Dim, SUDDEN+ 레인 커버, FAST/SLOW, Hit Error Bar, 실시간 배속 조절, 일시정지/빠른 재시작, VFX 히트 버스트).

signal finished(result: String)

const Requests := preload("res://data/song_requests.gd")
const A = preload("res://scenes/ui/arcade_theme.gd")
const PLAYER_MAX_HP := 100.0
## RUSH: 맞힐 때마다 게이지가 정확도 x RUSH_GAIN만큼 차고, 가득 차면 단계가 오른다 (최대 x5).
## RUSH x2 이상은 보스 돌파 보너스를 쌓고, x5 도달 시 방어 1회(SHIELD)가 충전된다. MISS가 나면 x1, 게이지 0으로 돌아간다.
const RUSH_GAIN := 4.0
const RUSH_MAX := 5
## 판정선 히트 이펙트가 보이는 시간(초)
const HIT_FX_TIME := 0.24
const MAX_SPARKS := 72
const COMBO_MILESTONE := 50
## 승패를 가른 일격 뒤, 결과창이 뜨기까지 보여 주는 시간(초)
const BLOW_TIME := 0.7
const RESUME_COUNT := 3.0
const PERFECT_WINDOW_MS := 48.0
const MAX_GIMMICK_BONUS_P := 30
const HIT_FLASH := preload("res://scenes/fx/hit_flash.gdshader")
const LIVE2D_ACTOR := preload("res://scenes/live2d/live2d_actor.tscn")
const LIVE2D_REGISTRY := preload("res://data/live2d_registry.gd")

var _cutin_root: Control = null
var _cutin_actor_mount: Node2D = null
var _cutin_actor: Node2D = null
var _cutin_actor_id := ""
var _cutin_title: Label = null
var _cutin_sub: Label = null
var _cutin_flash: ColorRect = null
var _cutin_tween: Tween = null

var _lane_x := 140.0
var _lane_width := 400.0
var _stage: Texture2D
var _sprite: Texture2D
var _sprite_alt: Texture2D
var _vfx_textures: Dictionary = {}
var _accuracy: Label
var _rank_badge: Label
var _miss: Label
var _enemy_hp: Label
var _player_hp: Label
var _shield_badge: Label = null
var _boss_rush_badge: Label = null
var _rush: Label
var _track_info: Label
var _track_format: String
var _speed_toast: Label
var _gimmick_banner: Label
var _phase_toast: Label = null
var _phase_toast_timer := 0.0
var _cached_phase_toast_style: StyleBoxFlat = null
var _intro_panel: Panel = null
var _intro_done := false
var _progress := 0.0
var _length_ms := 1.0
var _bpm := 120.0
var _enemy_id := "challenger"

var def: Dictionary = {}
var enemy_name := ""
var enemy_look: Dictionary = {}
var enemy_max_hp := 0.0
var enemy_hp := 0.0
var enemy_attack := 10.0
var player_max_hp := PLAYER_MAX_HP
var player_hp := PLAYER_MAX_HP
var options: Array = []

var combo := 0
var max_combo := 0
var counts := {"PERFECT": 0, "GREAT": 0, "GOOD": 0, "MISS": 0}
var fast_count := 0
var slow_count := 0
var _hit_errors: Array = [] # 최근 판정 오차 기록: [err_ms, age_sec]
var _indicator_ema := 0.0
var _accuracy_sum := 0.0
var _combo_bonus_sum := 0.0
var _judged_count := 0
var _combo_mult := 1.0
var rush_level := 1
var rush_gauge := 0.0
var _best_rush := 1
var _full_rate_count := 0
var _key_count := 4
var _flash := {} # 레인 -> [남은 시간, 색, vfx_key]
var _rush_flash := 0.0
var _speed_toast_timer := 0.0
var _miss_fx_timer := 0.0
var _post_fx: Dictionary = {}
var _rush_liquid_clip: Control = null
var _rush_liquid: Node2D = null
var _rush_fill_display := 0.0
var _judge_tween: Tween
var _combo_tween: Tween
var _hit_sounds := {} # 효과음 이름 -> 리듬 엔진에 등록한 번호
var _sparks: Array = [] # 판정선에서 튀는 불꽃: [위치, 속도, 남은 시간, 색]
var _hold_spark_timer := 0.0
var _enemy_hits: Array = [] # 적 몸에 터지는 타격: [위치, 남은 시간, vfx_key]
var _enemy_recoil := 0.0 # 적이 맞고 밀려난 정도 1 -> 0
var _enemy_flash := 0.0
var _enemy_lunge := 0.0 # 적이 때리려고 다가온 정도 1 -> 0
var _player_hurt := 0.0
var _guard_flash := 0.0
var _enemy_trail := 1.0 # HP 막대에서 방금 깎인 부분을 뒤따라 지우는 위치
var _player_trail := 1.0
var _blow := 0.0 # 마지막 일격 뒤 흐른 시간. 0이면 아직
var _blow_on_enemy := false
var _enemy_draw_key := Vector4(-999.0, -1.0, -1.0, -1.0)
var _enemy_draw_extra := Vector3(-1.0, -1.0, -1.0)
var _enemy_draw_blow := -1.0
var _enemy_draw_alt := false
var _bg_redraw_acc := 0.0
var _fx_dirty := true
var _last_hud_sig := Vector4(-1.0, -1.0, -1.0, -1.0)
@onready var _enemy := Node2D.new()
@onready var _fx := Node2D.new()

var _support: Panel
var _penalty_status: Label
var _tier_labels: Dictionary = {}
var _active_penalties: Dictionary = {}
var _base_scroll_speed := 0.9
var _base_fade_in := 0.0
var _base_judge_scale := 1.0
var _penalty_flash := 0.0
var _penalty_fx_timer := 0.0
var _shield := false
var _last_second := 0.0
var _displayed_support_sig := ""

var _gimmick_def: Dictionary = {}
var _gimmick_times: Array = []
var _gimmick_next_idx := 0
var _gimmick_warn_idx := 0
var _gimmick_warn_active := false
var _active_gimmick: Dictionary = {}
var _gimmick_time_left := 0.0
var _gimmick_flash := 0.0
var _gimmick_hits := 0
var _gimmick_misses := 0
var _gimmick_bonus_p := 0
var _b12_phase := 0
var _b12_phase_flash := 0.0
var _clear_acc := 80.0
var _total_judgements := 1
var _settings_dirty := false
var _cached_banner_style: StyleBoxFlat = null
var _enemy_hp_penalty := 0.0

var _paused := false
var _pause_layer: CanvasLayer
var _pause_list: ItemList
var _resume_time := 0.0 # 다시 시작하기까지 남은 시간. 0이면 세는 중이 아니다
var _resume_label: Label

var _ended := false
var _playing_outro := false
var _won_battle := false
var _result := ""
var _can_retry := false
var _broadcast := false
var _request_id := ""
var _saved_vsync := DisplayServer.VSYNC_ENABLED

@onready var playfield: RhythmPlayfield = $Playfield
@onready var judge_label: Label = $UI/Judge
@onready var combo_label: Label = $UI/Combo
@onready var enemy_label: Label = $UI/EnemyName
@onready var song_label: Label = $UI/Song
@onready var option_label: Label = $UI/Options
@onready var result_label: Label = $UI/Result


## def: Battles.get_def() 결과, 또는 자유곡 {"name", "look", "chart_path", "chart_entry", "attack", "hp_ratio"}
func setup(p_def: Dictionary) -> void:
	def = p_def
	_broadcast = p_def.get("broadcast", false)
	_request_id = p_def.get("request_id", "")
	if def.has("enemy"):
		enemy_name = Cast.name_of(def["enemy"])
		enemy_look = Cast.get_person(def["enemy"])
	else:
		enemy_name = def.get("name", "???")
		enemy_look = def.get("look", Cast.get_person("challenger"))
	enemy_attack = float(def.get("attack", 10))
	_clear_acc = float(def.get("clear_acc", 75.0))
	if def.has("id"):
		options = GameState.options_equipped.duplicate()
	elif def.has("jukebox_options"):
		options = Array(def.get("jukebox_options", [])).duplicate()
	else:
		options = []
	for o in def.get("forced_options", []):
		if not o in options:
			options.append(o)
	if "random" in options:
		options.erase("mirror")


func _is_practice() -> bool:
	return bool(def.get("practice_no_fail", false))


func _is_b12_finale() -> bool:
	return _request_id == "b12" or String(def.get("id", def.get("replay_id", ""))) == "b12"


func get_battle_summary() -> Dictionary:
	var won := _won_battle
	var acc := get_accuracy()
	var is_auto := playfield.auto_play if is_instance_valid(playfield) else false
	var practice := _is_practice()
	var risky := false
	for o in options:
		if Options.is_risky(o):
			risky = true
			break
	var medal := 0
	if won:
		if is_auto:
			medal = 1
		elif counts["MISS"] == 0 and _judged_count > 0 and _full_rate_count == _judged_count:
			medal = 5
		elif counts["MISS"] == 0 and _judged_count > 0:
			medal = 4
		elif acc >= 97.0:
			medal = 3
		else:
			medal = 2
	return {
		"won": won,
		"accuracy": acc,
		"rank": rank_of(acc),
		"medal": medal,
		"max_combo": max_combo,
		"best_rush": _best_rush,
		"counts": counts.duplicate(),
		"risky_clear": won and risky and not is_auto and not practice,
		"bonus_points": _gimmick_bonus_p if (won and not is_auto and not practice) else 0,
		"player_hp": player_hp,
		"player_max_hp": player_max_hp,
		"auto_play": is_auto,
		"practice": practice,
		"battle_id": String(def.get("id", def.get("replay_id", ""))),
	}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# 입력 지연을 줄이기 위해 전투 중에는 수직 동기화를 끈다
	_saved_vsync = DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

	enemy_label.text = enemy_name
	var bg_name := String(def.get("bg", "arena"))
	_enemy_id = String(def.get("enemy", "challenger"))
	_stage = load("res://assets/battle_bg/%s.png" % bg_name)
	if def.get("id", "") == "b01" or _request_id == "b01":
		_sprite = A.sprite("battle_sprites", "remilia_prologue")
	if _sprite == null:
		_sprite = A.sprite("battle_sprites", _enemy_id)
	_sprite_alt = A.sprite("battle_sprites", _enemy_id + "_alt")
	for vk in ["hit_perfect", "hit_great", "hit_miss"]:
		_vfx_textures[vk] = A.sprite("vfx", vk)
	result_label.hide()
	result_label.add_theme_stylebox_override("normal", A.make_pixel_box(A.SURFACE, A.CRIMSON, 3))
	_enemy.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_enemy.material = ShaderMaterial.new()
	_enemy.material.shader = HIT_FLASH
	_enemy.draw.connect(_draw_enemy)
	add_child(_enemy)
	# 레인 위에 그리는 효과 (판정선 빛, VFX 히트 버스트, SUDDEN+ 커버, Hit Error Bar, RUSH 테두리)
	_fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fx.draw.connect(_draw_fx)
	add_child(_fx)
	judge_label.pivot_offset = judge_label.size / 2.0
	combo_label.add_theme_font_size_override("font_size", 64)
	combo_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))

	# DJMAX / EZ2ON 필수 플레이필드 설정 적용 (구버전 네이티브 바이너리와도 호환되도록 안전 체크)
	playfield.offset_ms = GameState.audio_offset_ms
	playfield.auto_play = GameState.auto_play or def.get("auto_once", false)
	playfield.scroll_speed = GameState.scroll_speed
	playfield.volume = GameState.volume
	playfield.judge_y = 600.0 + GameState.judge_line_offset
	if "audio_output_mode" in playfield:
		playfield.set("audio_output_mode", GameState.audio_output_mode)
	if "audio_device" in playfield:
		playfield.set("audio_device", GameState.audio_device)
	if "dsp_buffer_size" in playfield:
		playfield.set("dsp_buffer_size", GameState.dsp_buffer_size)
	if "polling_rate_hz" in playfield:
		playfield.set("polling_rate_hz", GameState.polling_rate_hz)
	if "visual_offset_ms" in playfield:
		playfield.set("visual_offset_ms", GameState.visual_offset_ms)
	if "key_beam" in playfield:
		playfield.set("key_beam", GameState.key_beam)
	if "note_shape" in playfield:
		var use_circle := GameState.note_shape == 1 or GameState.equipped_note_skin == "note_circle_prism"
		playfield.set("note_shape", 1 if use_circle else 0)

	playfield.judged.connect(_on_judged)
	playfield.chart_finished.connect(_on_chart_finished)

	var path: String = def["chart_path"]
	var entry: String = def.get("chart_entry", "")
	if entry == "" and path.get_extension().to_lower() == "osz":
		var list := RhythmChart.list_osz_charts(path)
		entry = list[0] if not list.is_empty() else ""
	var chart := RhythmChart.load(path, entry)
	if chart.get_error() != "":
		_show_error(chart.get_error())
		return
	song_label.text = chart.get_title()
	var font := song_label.get_theme_font("font")
	var font_size := song_label.get_theme_font_size("font_size")
	while font_size > 16 and font.get_string_size(song_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > 356:
		font_size -= 1
	song_label.add_theme_font_size_override("font_size", font_size)
	_length_ms = maxf(maxf(1.0, chart.get_last_note_ms()), float(def.get("duration_ms", 0)))
	_bpm = maxf(40.0, chart.get_bpm())
	_key_count = chart.get_key_count()
	if _key_count == 4 and "custom_keys" in playfield:
		playfield.set("custom_keys", GameState.active_4k_keys())
	if "note_skin" in playfield:
		playfield.set("note_skin", GameState.equipped_note_skin_index())
	_lane_width = minf(playfield.field_width, 100.0 * _key_count)
	_lane_x = playfield.field_center_x - _lane_width / 2
	combo_label.visible = GameState.show_combo
	judge_label.visible = GameState.show_judge
	combo_label.position = Vector2(_lane_x, clampf(170.0 + GameState.combo_y_offset, 30.0, 520.0))
	combo_label.size = Vector2(_lane_width, 80)
	combo_label.pivot_offset = combo_label.size / 2.0
	judge_label.position = Vector2(_lane_x, clampf(380.0 + GameState.judge_y_offset, 120.0, 560.0))
	judge_label.size = Vector2(_lane_width, 46)
	judge_label.pivot_offset = judge_label.size / 2.0
	_gimmick_def = {} if def.get("disable_gimmick", false) else def.get("gimmick", {})
	_gimmick_times = [] if _gimmick_def.is_empty() else def.get("gimmick_times_ms", [])
	_gimmick_next_idx = 0
	_gimmick_warn_idx = 0
	_gimmick_warn_active = false
	_active_gimmick.clear()
	_gimmick_time_left = 0.0
	_gimmick_hits = 0
	_gimmick_misses = 0
	_gimmick_bonus_p = 0
	_b12_phase = 0
	_b12_phase_flash = 0.0
	_combo_bonus_sum = 0.0
	_enemy_hp_penalty = 0.0
	_shield = false
	_won_battle = false
	_apply_options(_key_count)
	var carry_max := float(def.get("carry_max_hp", -1.0))
	if carry_max > 0.0:
		player_max_hp = carry_max
	_base_scroll_speed = playfield.scroll_speed
	_base_fade_in = playfield.fade_in
	_base_judge_scale = playfield.judge_scale
	_build_hud(chart)
	_load_hit_sounds()
	var part: int = def.get("practice_part", 0)
	var started: bool
	if _is_practice() and part > 0:
		var span := _length_ms / 3.0
		started = playfield.start_section(chart, (part - 1) * span, part * span + (1 if part == 3 else 0))
		_length_ms = span
	else:
		started = playfield.start(chart)
	if not started:
		_show_error("오디오(FMOD)를 시작하지 못했어요. 출력 창의 오류를 확인해 주세요.")
		return
	_total_judgements = maxi(1, playfield.get_max_judgments())
	if playfield.get_failed_sound_count() > 0:
		push_warning("소리 파일 %d개를 읽지 못했습니다: %s" % [playfield.get_failed_sound_count(), path])
	enemy_max_hp = 100.0
	enemy_hp = 100.0
	var carry_hp := float(def.get("carry_hp", -1.0))
	player_hp = clampf(carry_hp, 1.0, player_max_hp) if carry_hp > 0.0 else player_max_hp
	_player_trail = player_hp / maxf(player_max_hp, 1.0)
	Audience.begin_battle(not def.get("forced_loss", false))
	Audience.stopped.connect(_stop_support)
	Audience.donation_penalty.connect(_on_donation_penalty)
	if Audience.active:
		_build_support()
	_post_fx = PluginBridge.setup_post_process(self, _battle_post_fx_profile(bg_name), GameState.post_fx_mode)
	_setup_rush_liquid()
	_setup_live2d_cutin()
	_update_stats()


func _battle_post_fx_profile(bg_name: String) -> Dictionary:
	var profile := {"reactive_aberration": true, "reactive_glitch": true}
	match bg_name:
		"castle", "castle_prologue", "castle_gate":
			profile["bloom"] = 0.20
			profile["bloom_threshold"] = 0.85
			profile["grade"] = {"exposure": 1.02, "contrast": 1.09, "saturation": 1.06, "tint": Color(1.05, 0.94, 0.97)}
		"arena", "arena_final":
			profile["bloom"] = 0.18
			profile["bloom_threshold"] = 0.86
			profile["grade"] = {"exposure": 1.02, "contrast": 1.06, "saturation": 1.04, "tint": Color(1.04, 0.99, 0.95)}
		"industrial", "industrial_deep":
			profile["bloom"] = 0.16
			profile["bloom_threshold"] = 0.83
			profile["grade"] = {"exposure": 1.03, "contrast": 1.08, "saturation": 1.00, "tint": Color(1.06, 0.99, 0.91)}
		"lake", "frost":
			profile["bloom"] = 0.14
			profile["bloom_threshold"] = 0.88
			profile["grade"] = {"exposure": 1.02, "contrast": 1.05, "saturation": 1.05, "tint": Color(0.93, 1.00, 1.07)}
		_:
			profile["bloom"] = 0.16
			profile["bloom_threshold"] = 0.86
			profile["grade"] = {"exposure": 1.02, "contrast": 1.05, "saturation": 1.02, "tint": Color.WHITE}
	return profile


func _apply_options(key_count: int) -> void:
	var names := []
	if _is_practice():
		names.append("PRACTICE")
	if playfield.auto_play:
		names.append("AUTO")
	for o in options:
		names.append(Options.name_of(o))
		match o:
			"lenient": playfield.judge_scale = 1.25
			"tough": player_max_hp = 150.0
			"combo": _combo_mult = 1.5
			"fade": playfield.fade_in = 0.45
			"fast": playfield.scroll_speed = GameState.scroll_speed * 1.5
	# random과 mirror가 함께 들어온 경우 random이 우선한다
	if "random" in options:
		var lanes := range(key_count)
		lanes.shuffle()
		playfield.lane_map = PackedInt32Array(lanes)
	elif "mirror" in options:
		var m := PackedInt32Array()
		for i in key_count:
			m.append(key_count - 1 - i)
		playfield.lane_map = m
	option_label.text = "   ".join(names)
	if names.is_empty():
		option_label.hide()
	else:
		var pill := A.make_pixel_box(Color(0.06, 0.04, 0.11, 0.80), A.BORDER, 1)
		pill.shadow_size = 0
		pill.content_margin_left = 10
		pill.content_margin_right = 10
		pill.content_margin_top = 2
		pill.content_margin_bottom = 2
		option_label.add_theme_stylebox_override("normal", pill)
		option_label.show()


func _format_track_info(shown_speed: float) -> String:
	var speed_str := "SPD %.1f" % shown_speed
	if "fast" in options:
		speed_str += " (x1.5)"
	return _track_format % speed_str


func _build_hud(chart: RhythmChart) -> void:
	var track: Dictionary = def
	if not def.has("id") and def["chart_path"].begins_with("res://songs/story/"):
		track = Battles.TRACKS.data.get(def["chart_path"].get_file().get_basename(), {})
	var rush_label := String(def.get("boss_rush_label", ""))
	if not _request_id.is_empty():
		rush_label = "신청곡"
	if not rush_label.is_empty():
		_boss_rush_badge = A.text($UI, rush_label, Rect2(1036, 3, 196, 21), 13, A.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		var bstamp := A.make_stamp(A.CRIMSON)
		bstamp.content_margin_top = 1
		bstamp.content_margin_bottom = 1
		_boss_rush_badge.add_theme_stylebox_override("normal", bstamp)
	var stamp_txt := String(track.get("tier", "FREE"))
	var stamp_fs := 21 if stamp_txt.length() >= 8 else 25
	var stamp := A.text($UI, stamp_txt, Rect2(676, 46, 162, 72), stamp_fs, A.BG_SHADOW, HORIZONTAL_ALIGNMENT_CENTER)
	stamp.add_theme_stylebox_override("normal", A.make_stamp(Color(track.get("color", "#b8adc8"))))
	_track_format = "%dK    %d BPM    %%s" % [_key_count, roundi(chart.get_bpm())]
	if "random" in def.get("forced_options", []):
		_track_format += "    RANDOM"
	_track_info = A.text($UI, _format_track_info(_display_speed()), Rect2(854, 87, 370, 30), 18, A.INK_MUTED)
	_enemy_hp = A.text($UI, "", Rect2(920, 439, 292, 38), 18, A.RED, HORIZONTAL_ALIGNMENT_RIGHT)
	_player_hp = A.text($UI, "", Rect2(1018, 532, 194, 38), 20, A.MINT, HORIZONTAL_ALIGNMENT_RIGHT)
	A.text($UI, GameState.player_name(), Rect2(676, 532, 120, 38), 20)
	_shield_badge = A.text($UI, "◆ SHIELD  방어 1회", Rect2(800, 538, 174, 26), 13, A.BG_SHADOW, HORIZONTAL_ALIGNMENT_CENTER)
	var sstamp := A.make_stamp(A.MINT)
	sstamp.content_margin_top = 2
	sstamp.content_margin_bottom = 2
	_shield_badge.add_theme_stylebox_override("normal", sstamp)
	_shield_badge.hide()
	A.text($UI, "ACC", Rect2(676, 614, 62, 46), 19, A.INK_MUTED)
	_accuracy = A.text($UI, "", Rect2(734, 614, 134, 46), 24, A.GOLD)
	_rank_badge = A.text($UI, "-", Rect2(870, 621, 46, 32), 18, A.BG_SHADOW, HORIZONTAL_ALIGNMENT_CENTER)
	_rank_badge.add_theme_stylebox_override("normal", A.make_stamp(A.GOLD))
	_miss = A.text($UI, "", Rect2(924, 614, 286, 46), 18, A.INK_MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	A.text($UI, "RUSH", Rect2(552, 40, 92, 44), 18, A.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_rush = A.text($UI, "", Rect2(552, 610, 92, 56), 28, A.GOLD, HORIZONTAL_ALIGNMENT_CENTER)

	_speed_toast = A.text($UI, "", Rect2(_lane_x, 112, _lane_width, 36), 22, A.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_speed_toast.add_theme_stylebox_override("normal", A.make_pixel_box(Color(0.08, 0.06, 0.14, 0.88), A.GOLD, 2))
	_speed_toast.hide()
	_gimmick_banner = A.text($UI, "", Rect2(666, 164, 556, 34), 15, A.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_gimmick_banner.add_theme_stylebox_override("normal", A.make_pixel_box(Color(0.09, 0.05, 0.16, 0.90), A.GOLD, 2))
	_gimmick_banner.hide()
	_phase_toast = A.text($UI, "", Rect2(666, 164, 556, 34), 15, A.MINT, HORIZONTAL_ALIGNMENT_CENTER)
	_phase_toast.add_theme_stylebox_override("normal", A.make_pixel_box(Color(0.07, 0.05, 0.14, 0.92), A.MINT, 2))
	_phase_toast.hide()
	_build_intro_overlay(track)
	_rush.pivot_offset = _rush.size / 2.0
	_resume_label = A.text($UI, "", Rect2(_lane_x, 250, _lane_width, 120), 88, A.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_resume_label.add_theme_constant_override("outline_size", 12)
	_resume_label.add_theme_color_override("font_outline_color", A.BG_SHADOW)
	_resume_label.hide()
	var hints := [
		[["key/1", "key/2"], "배속", "1/2"],
		["key/f5", "재시작", "F5"],
		["key/esc", "일시정지", "ESC"],
	]
	if _broadcast:
		hints.remove_at(1)
	var hud_hints := Ui.hint_bar(hints, 14, A.INK_MUTED, BoxContainer.ALIGNMENT_END)
	hud_hints.position = Vector2(656, 676)
	hud_hints.size = Vector2(576, 20)
	$UI.add_child(hud_hints)


## 리드인(song_ms < 0) 동안 보스 스테이지 영역에 등장 오버레이를 띄운다
func _build_intro_overlay(track: Dictionary) -> void:
	_intro_panel = Panel.new()
	_intro_panel.name = "BossIntroOverlay"
	_intro_panel.position = Vector2(658, 158)
	_intro_panel.size = Vector2(572, 272)
	_intro_panel.clip_contents = true
	_intro_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var accent := Color(String(track.get("color", "#ffcf76")))
	var box := A.make_pixel_box(Color(0.05, 0.03, 0.09, 0.84), accent, 2)
	box.shadow_size = 0
	_intro_panel.add_theme_stylebox_override("panel", box)
	$UI.add_child(_intro_panel)
	var tier_txt := String(track.get("tier", "FREE"))
	var goal_txt := "프롤로그 · 버티기" if def.get("forced_loss", false) else ("PRACTICE · 무실패 연습" if _is_practice() else "목표 정확도  %.0f%%" % _clear_acc)
	var badge := A.text(_intro_panel, tier_txt, Rect2(20, 22, 138, 30), 16, A.BG_SHADOW, HORIZONTAL_ALIGNMENT_CENTER)
	badge.add_theme_stylebox_override("normal", A.make_stamp(accent))
	A.text(_intro_panel, goal_txt, Rect2(170, 22, 382, 30), 17, A.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	var vs_lbl := A.text(_intro_panel, "VS  %s" % enemy_name, Rect2(20, 82, 532, 54), 34, A.INK, HORIZONTAL_ALIGNMENT_CENTER)
	vs_lbl.add_theme_constant_override("outline_size", 6)
	vs_lbl.add_theme_color_override("font_outline_color", A.BG_SHADOW)
	var hint_txt := ""
	var hint_col := A.INK_MUTED
	if not _gimmick_def.is_empty():
		hint_txt = "⚡ %s — %s" % [String(_gimmick_def.get("name", "")), String(_gimmick_def.get("desc", ""))]
		hint_col = Color(String(_gimmick_def.get("color", "#ffcf76")))
	elif _is_b12_finale():
		hint_txt = "FINAL STAGE · 순수 실력 승부 (기믹 없음)"
		hint_col = A.GOLD
	elif def.has("id") and not def.get("forced_loss", false):
		hint_txt = "순수 실력 승부 (기믹 없음)"
		hint_col = A.MINT
	else:
		hint_txt = song_label.text
	var hint_lbl := A.text(_intro_panel, hint_txt, Rect2(24, 152, 524, 52), 16, hint_col, HORIZONTAL_ALIGNMENT_CENTER)
	hint_lbl.clip_text = false
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if not _motion_fx():
		_intro_panel.modulate.a = 0.92


## RUSH 탱크 내부에 반응형 Liquid2D 에너지 수면을 띄운다 (화면 효과 끄기면 생략)
func _setup_rush_liquid() -> void:
	if not _motion_fx() or not PluginBridge.has_liquid():
		return
	_rush_liquid_clip = Control.new()
	_rush_liquid_clip.name = "RushLiquidClip"
	_rush_liquid_clip.position = Vector2(580, 96)
	_rush_liquid_clip.size = Vector2(36, 504)
	_rush_liquid_clip.clip_contents = true
	_rush_liquid_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rush_liquid_clip)
	move_child(_rush_liquid_clip, _fx.get_index())
	_rush_liquid = PluginBridge.spawn_liquid(
		_rush_liquid_clip, Rect2(0, 504, 36, 520), Color(A.RED, 0.42), 0.045, 2.8, 0.55)


## 타격음은 곡과 같은 출력으로 내야 늦지 않으므로 리듬 엔진에 넘겨 둔다
func _load_hit_sounds() -> void:
	for id in ["hit_perfect", "hit_great", "hit_miss"]:
		var wav := load("res://assets/sfx/%s.wav" % id) as AudioStreamWAV
		if wav and wav.format == AudioStreamWAV.FORMAT_16_BITS:
			_hit_sounds[id] = playfield.add_hit_sound(wav.data, wav.mix_rate, 2 if wav.stereo else 1)


func _play_hit_sound(id: String, volume_db: float) -> void:
	if not _hit_sounds.has(id) or not playfield.play_hit_sound(_hit_sounds[id], db_to_linear(volume_db)):
		Game.play_sfx(id, volume_db)


func _display_speed() -> float:
	return GameState.display_speed()


func _adjust_live_speed(delta_step: int) -> void:
	var shown := GameState.step_scroll_speed(delta_step)
	_track_info.text = _format_track_info(shown)
	var mult := 1.5 if "fast" in options else 1.0
	_base_scroll_speed = GameState.scroll_speed * mult
	_apply_penalty_modifiers()
	_settings_dirty = true
	var penalty_mult := _active_speed_mult()
	var suffix := ""
	if mult > 1.0:
		suffix += " (x1.5)"
	if penalty_mult > 1.0:
		suffix += " [후원 x%.2f]" % penalty_mult
	_speed_toast.text = "SPEED  %.1f%s" % [shown, suffix]
	_speed_toast.show()
	_speed_toast_timer = 1.15
	Game.play_sfx("cursor", -6.0)


func _capped_combo_bonus() -> float:
	var cap_ratio := 0.06 if "combo" in options else 0.04
	return minf(_combo_bonus_sum, float(_total_judgements) * cap_ratio)


func _effective_accuracy() -> float:
	var base_eff := (_accuracy_sum + _capped_combo_bonus()) / maxi(_judged_count, 1) * 100.0
	var burst_bonus := maxf(0.0, -_enemy_hp_penalty) * (_clear_acc / 100.0)
	return base_eff + burst_bonus


func _recompute_enemy_hp(final_eval := false) -> void:
	if def.get("forced_loss", false):
		enemy_hp = 100.0
		return
	if _judged_count <= 0:
		enemy_hp = 100.0
		return
	var denom_notes := _judged_count if final_eval else _total_judgements
	var target_sum := maxf(1.0, float(denom_notes) * (_clear_acc / 100.0))
	var progress := clampf((_accuracy_sum + _capped_combo_bonus()) / target_sum, 0.0, 1.0)
	enemy_hp = clampf((1.0 - progress) * 100.0 + _enemy_hp_penalty, 0.0, 100.0)


func _update_stats() -> void:
	_recompute_enemy_hp()
	var acc := get_accuracy()
	_accuracy.text = "%.2f%%" % acc if _judged_count else "--.--%"
	_rank_badge.text = rank_of(acc) if _judged_count else "-"
	_miss.text = "MAX %d   MISS %d" % [max_combo, counts["MISS"]]
	_rush.text = "x%d" % rush_level
	if not _request_id.is_empty():
		var request: Dictionary = Requests.SONGS[_request_id]
		var value: int = max_combo if request.stat == "COMBO" else counts[request.stat]
		var met := Requests.met_goal(_request_id, value)
		_boss_rush_badge.text = "%s %s %d / %d" % ["★" if met else "☆", request.stat, value, request.goal]
	if def.get("forced_loss", false):
		_enemy_hp.text = "프롤로그  ·  버티기"
	elif enemy_hp <= 0.0:
		_enemy_hp.text = "목표 달성  ·  곡 끝까지 버티기"
	else:
		_enemy_hp.text = "목표 %.0f%% | HP %d%%" % [_clear_acc, ceili(maxf(0.0, enemy_hp))]
	var shown_hp := ceili(player_hp) if player_hp > 0.0 else 0
	_player_hp.text = "HP  %d / %d" % [shown_hp, roundi(player_max_hp)]
	if _shield_badge:
		_shield_badge.visible = _shield


func _active_speed_mult() -> float:
	var mult := 1.0
	for p in _active_penalties.values():
		mult = maxf(mult, float(p.get("speed_mult", 1.0)))
	return mult


func _apply_penalty_modifiers() -> void:
	_apply_playfield_modifiers()


func _apply_playfield_modifiers() -> void:
	if not is_instance_valid(playfield):
		return
	var speed_mult := 1.0
	var fade_in := _base_fade_in
	var judge_mult := 1.0
	for p in _active_penalties.values():
		speed_mult = maxf(speed_mult, float(p.get("speed_mult", 1.0)))
		fade_in = maxf(fade_in, float(p.get("fade_in", 0.0)))
		judge_mult = minf(judge_mult, float(p.get("judge_scale", 1.0)))
	if not _active_gimmick.is_empty():
		speed_mult *= float(_active_gimmick.get("speed_mult", 1.0))
		fade_in = maxf(fade_in, float(_active_gimmick.get("fade_in", 0.0)))
		judge_mult *= float(_active_gimmick.get("judge_scale", 1.0))
	# 기믹·후원·고속 옵션이 겹쳐도 노트 시인성을 해치지 않도록 합산 배속 상한 적용
	speed_mult = minf(speed_mult, 1.6)
	var max_total_speed := maxf(GameState.scroll_speed, 0.01) * 2.2
	playfield.scroll_speed = minf(_base_scroll_speed * speed_mult, max_total_speed)
	playfield.fade_in = clampf(fade_in, 0.0, 0.55)
	playfield.judge_scale = clampf(_base_judge_scale * judge_mult, 0.65, 1.5)


func _set_banner(text: String, col: Color, bg := Color(0.09, 0.05, 0.16, 0.92)) -> void:
	if not _gimmick_banner:
		return
	if _phase_toast:
		_phase_toast.hide()
		_phase_toast_timer = 0.0
	if _cached_banner_style == null:
		_cached_banner_style = A.make_pixel_box(bg, col, 2)
	else:
		_cached_banner_style.bg_color = bg
		_cached_banner_style.border_color = col
	_gimmick_banner.text = text
	_gimmick_banner.add_theme_color_override("font_color", col)
	_gimmick_banner.add_theme_stylebox_override("normal", _cached_banner_style)
	_gimmick_banner.show()


func _show_phase_toast(text: String, col: Color, duration := 2.4, bg := Color(0.07, 0.05, 0.14, 0.92)) -> void:
	if not _phase_toast:
		return
	if _cached_phase_toast_style == null:
		_cached_phase_toast_style = A.make_pixel_box(bg, col, 2)
	else:
		_cached_phase_toast_style.bg_color = bg
		_cached_phase_toast_style.border_color = col
	_phase_toast.text = text
	_phase_toast.add_theme_color_override("font_color", col)
	_phase_toast.add_theme_stylebox_override("normal", _cached_phase_toast_style)
	_phase_toast.show()
	_phase_toast_timer = duration


func _show_gimmick_warning(rem_sec: float) -> void:
	if _gimmick_def.is_empty():
		return
	var gname := String(_gimmick_def.get("name", ""))
	var gdesc := String(_gimmick_def.get("desc", ""))
	var col := Color(1.0, 0.72, 0.22) if int(rem_sec * 4.0) % 2 == 0 else Color(1.0, 0.34, 0.38)
	_set_banner("⚠ %.1f초 후 기믹: %s (%s)" % [maxf(0.0, rem_sec), gname, gdesc], col, Color(0.18, 0.05, 0.08, 0.94))


func _trigger_boss_gimmick() -> void:
	if _gimmick_def.is_empty():
		return
	_gimmick_warn_active = false
	_active_gimmick = _gimmick_def.duplicate(true)
	_gimmick_time_left = float(_gimmick_def.get("duration", 8.0))
	_gimmick_flash = 1.0
	_gimmick_hits = 0
	_gimmick_misses = 0
	_apply_playfield_modifiers()
	var col := Color(String(_gimmick_def.get("color", "#ffd74b")))
	_set_banner("⚡ %s — %s" % [String(_gimmick_def.get("name", "")), String(_gimmick_def.get("desc", ""))], col)
	Game.play_sfx("rush_up", -5.0)
	_play_live2d_cutin(String(def.get("enemy", "remilia")), "battle", "기믹 발동", String(_gimmick_def.get("name", "")), col)


func _setup_live2d_cutin() -> void:
	if not GameState.live2d_battle_cutin or DisplayServer.get_name() == "headless":
		return
	var panel := Panel.new()
	panel.name = "Live2DCutIn"
	panel.position = Vector2(1290, 34)
	panel.size = Vector2(540, 126)
	panel.clip_contents = true
	panel.visible = false
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", A.make_pixel_box(Color(0.08, 0.04, 0.14, 0.94), A.GOLD, 3))
	$UI.add_child(panel)
	_cutin_root = panel

	_cutin_actor_mount = Node2D.new()
	panel.add_child(_cutin_actor_mount)

	_cutin_flash = ColorRect.new()
	_cutin_flash.color = Color(1.0, 0.85, 0.45, 0.0)
	_cutin_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cutin_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_cutin_flash)

	_cutin_title = A.text(panel, "", Rect2(18, 22, 330, 42), 26, A.GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_cutin_title.add_theme_constant_override("outline_size", 6)
	_cutin_title.add_theme_color_override("font_outline_color", A.BG_SHADOW)
	_cutin_sub = A.text(panel, "", Rect2(20, 68, 330, 32), 16, A.INK, HORIZONTAL_ALIGNMENT_LEFT)
	_cutin_sub.add_theme_constant_override("outline_size", 4)
	_cutin_sub.add_theme_color_override("font_outline_color", A.BG_SHADOW)


func _play_live2d_cutin(char_id: String, expr: String, title_txt: String, sub_txt: String, accent := A.GOLD) -> void:
	if _cutin_root == null or not is_instance_valid(_cutin_root) or not GameState.live2d_battle_cutin:
		return
	var target_id := char_id if LIVE2D_REGISTRY.has_actor(char_id) else "remilia"
	if _cutin_actor == null or not is_instance_valid(_cutin_actor) or _cutin_actor_id != target_id:
		if _cutin_actor != null and is_instance_valid(_cutin_actor):
			_cutin_actor.queue_free()
		_cutin_actor_id = target_id
		_cutin_actor = LIVE2D_ACTOR.instantiate() as Node2D
		_cutin_actor_mount.add_child(_cutin_actor)
		# 정사각형 초상과 파츠 모델은 컷인 안에 맞추고 전신 도트는 상반신을 보여 준다.
		var height := 108.0 if target_id == "lion" or LIVE2D_REGISTRY.has_genuine_live2d(target_id) else 232.0
		_cutin_actor_mount.position = Vector2(430, height + 16)
		_cutin_actor.call("setup_character", target_id, "", height, -1)
	_cutin_actor.call("set_expression", expr)
	_cutin_actor.call("play_motion", "cheer" if expr == "cheer" else "attack", false)
	_cutin_title.text = title_txt
	_cutin_title.add_theme_color_override("font_color", accent)
	_cutin_sub.text = sub_txt
	_cutin_root.add_theme_stylebox_override("panel", A.make_pixel_box(Color(0.08, 0.04, 0.14, 0.94), accent, 3))
	if _cutin_tween != null:
		_cutin_tween.kill()
	_cutin_root.visible = true
	_cutin_root.position = Vector2(1290, 34)
	_cutin_root.modulate.a = 1.0
	_cutin_flash.color = Color(accent.r, accent.g, accent.b, 0.55)
	_cutin_tween = create_tween()
	_cutin_tween.tween_property(_cutin_root, "position:x", 686.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_cutin_tween.parallel().tween_property(_cutin_flash, "color:a", 0.0, 0.28)
	_cutin_tween.tween_interval(0.72)
	_cutin_tween.tween_property(_cutin_root, "position:x", 1290.0, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_cutin_tween.tween_callback(func():
		if is_instance_valid(_cutin_root):
			_cutin_root.visible = false
	)


func _clear_live2d_cutin() -> void:
	if _cutin_tween != null:
		_cutin_tween.kill()
		_cutin_tween = null
	if _cutin_actor != null and is_instance_valid(_cutin_actor):
		_cutin_actor.queue_free()
	_cutin_actor = null
	_cutin_actor_id = ""
	if _cutin_root != null and is_instance_valid(_cutin_root):
		_cutin_root.queue_free()
	_cutin_root = null


func _end_boss_gimmick(natural_end := false) -> void:
	if _active_gimmick.is_empty() and _gimmick_time_left <= 0.0 and not _gimmick_warn_active:
		return
	var ended_gimmick := _active_gimmick.duplicate(true)
	_active_gimmick.clear()
	_gimmick_time_left = 0.0
	_gimmick_flash = 0.0
	_gimmick_warn_active = false
	if _gimmick_banner:
		_gimmick_banner.hide()
	_apply_playfield_modifiers()
	if natural_end and not _ended and not ended_gimmick.is_empty():
		var gname := String(ended_gimmick.get("name", ""))
		var zero_miss := _gimmick_misses == 0 and _gimmick_hits > 0
		var zm_heal := float(ended_gimmick.get("zero_miss_heal", 0.0))
		var zm_rush := float(ended_gimmick.get("zero_miss_rush", 0.0))
		var hold_req := int(ended_gimmick.get("hold_rush_shield", 0))
		if zm_heal > 0.0 or zm_rush > 0.0:
			if zero_miss:
				player_hp = minf(player_max_hp, player_hp + zm_heal)
				if zm_rush > 0.0:
					_add_rush_gauge(zm_rush)
				_show_phase_toast("✓ %s 방어 성공!  HP +%d · RUSH +%d" % [gname, roundi(zm_heal), roundi(zm_rush)], A.MINT)
				Game.play_sfx("puzzle_ok", -4.0)
			else:
				_show_phase_toast("%s 종료 (MISS %d)" % [gname, _gimmick_misses], A.INK_MUTED, 1.8)
		elif bool(ended_gimmick.get("zero_miss_rush_up", false)):
			if zero_miss:
				_level_up_rush()
				_show_phase_toast("✓ %s 대성공!  RUSH x%d" % [gname, rush_level], A.GOLD)
			else:
				_show_phase_toast("%s 종료 (MISS %d)" % [gname, _gimmick_misses], A.INK_MUTED, 1.8)
		elif hold_req > 0:
			if rush_level >= hold_req:
				_shield = true
				_guard_flash = maxf(_guard_flash, 0.85)
				_show_phase_toast("✓ %s 돌파!  방어 1회(SHIELD) 획득" % gname, A.MINT)
				Game.play_sfx("puzzle_ok", -4.0)
			else:
				_show_phase_toast("%s 종료 (RUSH x%d)" % [gname, rush_level], A.INK_MUTED, 1.8)
		elif int(ended_gimmick.get("perfect_bonus_p", 0)) > 0:
			_show_phase_toast("✓ %s 종료!  누적 보너스 +%dP" % [gname, _gimmick_bonus_p], A.GOLD)
		elif bool(ended_gimmick.get("stage_spotlight", false)):
			if zero_miss:
				_show_phase_toast("✓ %s 완벽 소화!" % gname, A.GOLD)
			else:
				_show_phase_toast("%s 종료" % gname, A.INK_MUTED, 1.8)
		else:
			_show_phase_toast("✓ %s 완료!" % gname, Color(String(ended_gimmick.get("color", "#61e5bd"))), 1.8)
		_update_stats()


func _clear_penalties() -> void:
	_active_penalties.clear()
	_penalty_flash = 0.0
	if _penalty_fx_timer > 0.0 and _miss_fx_timer <= 0.0:
		PluginBridge.set_fx(_post_fx, "aberration", 0.0)
	_penalty_fx_timer = 0.0
	_apply_playfield_modifiers()


func _disconnect_audience() -> void:
	if Audience.stopped.is_connected(_stop_support):
		Audience.stopped.disconnect(_stop_support)
	if Audience.donation_penalty.is_connected(_on_donation_penalty):
		Audience.donation_penalty.disconnect(_on_donation_penalty)


func _on_donation_penalty(effect: Dictionary) -> void:
	if _ended or not Audience.penalties_allowed or effect.is_empty():
		return
	if bool(effect.get("rush_reset", false)):
		rush_level = 1
		rush_gauge = 0.0
	var rush_drain := float(effect.get("rush_drain", 0.0))
	if rush_drain > 0.0:
		rush_gauge = maxf(0.0, rush_gauge - rush_drain)
	var heal_ratio := float(effect.get("boss_heal_ratio", 0.0))
	if heal_ratio > 0.0:
		_enemy_hp_penalty = minf(100.0, _enemy_hp_penalty + heal_ratio * 100.0)
	var dmg := float(effect.get("player_damage", 0.0))
	if dmg > 0.0:
		player_hp = maxf(1.0, player_hp - dmg)
		if _motion_fx():
			_player_hurt = maxf(_player_hurt, 0.75)
	var duration := float(effect.get("duration", 0.0))
	var tier_id := String(effect.get("id", ""))
	if duration > 0.0 and not tier_id.is_empty():
		_active_penalties[tier_id] = {
			"name": String(effect.get("name", tier_id)),
			"short_name": String(effect.get("short_name", tier_id)),
			"time_left": duration,
			"speed_mult": float(effect.get("speed_mult", 1.0)),
			"fade_in": float(effect.get("fade_in", 0.0)),
			"judge_scale": float(effect.get("judge_scale", 1.0)),
		}
		_apply_penalty_modifiers()
	if _motion_fx():
		_penalty_flash = 1.0
		_penalty_fx_timer = 0.20
	if Audience.active and not _support:
		_build_support()
	_update_stats()
	_refresh_support_hud()


func _build_support() -> void:
	_support = Panel.new()
	_support.position = Vector2(5, 66 if Audience.penalties_allowed else 86)
	_support.size = Vector2(94, 434 if Audience.penalties_allowed else 124)
	_support.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_support.add_theme_stylebox_override("panel", A.make_pixel_box())
	$UI.add_child(_support)
	var tag := A.text(_support, "리허설" if Audience.demo else "LIVE", Rect2(0, 0, 94, 34), 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	tag.add_theme_stylebox_override("normal", A.make_stamp(A.CRIMSON))
	if not Audience.penalties_allowed:
		var excluded := A.text(_support, "프롤로그 제외", Rect2(4, 42, 86, 72), 16, A.INK_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		excluded.clip_text = false
		excluded.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return
	A.text(_support, "후원 패널티", Rect2(4, 38, 86, 20), 13, A.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_penalty_status = A.text(_support, "대기 중", Rect2(4, 60, 86, 132), 14, A.INK_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_penalty_status.clip_text = false
	_penalty_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	A.text(_support, "후원 구간", Rect2(4, 196, 86, 20), 13, A.INK_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_tier_labels.clear()
	for i in Audience.PENALTY_TIERS.size():
		var tier: Dictionary = Audience.PENALTY_TIERS[i]
		var y := 220 + i * 40
		var head := A.text(_support, "%s %s" % [tier["short_amount"], tier["short_name"]], Rect2(4, y, 86, 18), 13, A.INK, HORIZONTAL_ALIGNMENT_CENTER)
		_tier_labels[String(tier["id"])] = head
		var sub_col := A.RED if int(tier["min_amount"]) >= 30000 else A.INK_MUTED
		A.text(_support, String(tier["hud_detail"]), Rect2(4, y + 18, 86, 16), 11, sub_col, HORIZONTAL_ALIGNMENT_CENTER)
	_displayed_support_sig = ""
	_refresh_support_hud()


func _refresh_support_hud() -> void:
	if not _support or not _penalty_status:
		return
	var lines := PackedStringArray()
	for tier in Audience.PENALTY_TIERS:
		var id := String(tier["id"])
		if _active_penalties.has(id):
			var rem := ceili(maxf(0.0, float(_active_penalties[id]["time_left"])))
			lines.append("%s %d초" % [tier["short_name"], rem])
	var text := "대기 중" if lines.is_empty() else "\n".join(lines)
	if text == _displayed_support_sig:
		return
	_displayed_support_sig = text
	_penalty_status.text = text
	_penalty_status.add_theme_color_override("font_color", A.INK_MUTED if lines.is_empty() else A.RED)
	for tier_id in _tier_labels:
		var active_tier := _active_penalties.has(tier_id)
		_tier_labels[tier_id].add_theme_color_override("font_color", A.GOLD if active_tier else A.INK)


func _stop_support() -> void:
	_clear_penalties()
	if _support:
		_support.queue_free()
		_support = null
		_penalty_status = null
		_tier_labels.clear()
		_displayed_support_sig = ""


func _tick_support(seconds: float) -> void:
	if not _support:
		_build_support()
	if not Audience.penalties_allowed or _active_penalties.is_empty():
		_refresh_support_hud()
		return
	if seconds > 0.0:
		var expired := false
		for tier_id in _active_penalties.keys():
			_active_penalties[tier_id]["time_left"] -= seconds
			if _active_penalties[tier_id]["time_left"] <= 0.0:
				_active_penalties.erase(tier_id)
				expired = true
		if expired:
			_apply_penalty_modifiers()
	_refresh_support_hud()


func _exit_tree() -> void:
	_clear_live2d_cutin()
	_close_pause()
	_end_boss_gimmick()
	_disconnect_audience()
	if _settings_dirty:
		_settings_dirty = false
		GameState.save_settings()
	if not _ended:
		_clear_penalties()
		Audience.end_battle()
	GameState.apply_fps()


func _update_intro_overlay(song_ms: float) -> void:
	if _intro_done or not is_instance_valid(_intro_panel):
		return
	if song_ms >= 0.0 or _ended:
		_intro_panel.hide()
		_intro_done = true
		return
	if not _motion_fx():
		_intro_panel.visible = song_ms < -150.0
		return
	var lead_in := maxf(500.0, float(playfield.get("lead_in_ms"))) if ("lead_in_ms" in playfield) else 2000.0
	var elapsed := song_ms + lead_in
	var fade_in_a := clampf(elapsed / 240.0, 0.0, 1.0)
	var fade_out_a := clampf(-song_ms / 380.0, 0.0, 1.0)
	_intro_panel.modulate.a = minf(fade_in_a, fade_out_a)
	_intro_panel.visible = _intro_panel.modulate.a > 0.02


func _check_b12_phase() -> void:
	if not _is_b12_finale():
		return
	if _b12_phase < 1 and _progress >= 0.33:
		_b12_phase = 1
		_b12_phase_flash = 1.0
		_show_phase_toast("PHASE II — OVERDRIVE", A.CRIMSON, 2.8, Color(0.16, 0.03, 0.08, 0.94))
		_play_live2d_cutin("remilia", "battle", "PHASE II", "OVERDRIVE", A.CRIMSON)
		Game.play_sfx("rush_up", -4.0)
	elif _b12_phase < 2 and _progress >= 0.66:
		_b12_phase = 2
		_b12_phase_flash = 1.0
		_show_phase_toast("FINAL PHASE — RE; OVER ME", A.GOLD, 3.2, Color(0.18, 0.05, 0.06, 0.94))
		_play_live2d_cutin("remilia", "cheer", "FINAL PHASE", "RE; OVER ME", A.GOLD)
		Game.play_sfx("rush_up", -2.0)


func _process(delta: float) -> void:
	if _resume_time > 0.0:
		_tick_resume(delta)
	if _paused:
		return
	var song_ms := playfield.get_song_time_ms() if is_instance_valid(playfield) else 0.0
	if not _ended:
		if _playing_outro and song_ms + playfield.offset_ms >= _length_ms:
			_on_chart_finished()
			return
		_update_intro_overlay(song_ms)
		_progress = clampf(song_ms / _length_ms, 0, 1)
		_check_b12_phase()
		var second := maxf(0.0, song_ms / 1000.0)
		var song_dt := maxf(0.0, second - _last_second)
		if Audience.active:
			_tick_support(second - _last_second)
		if not _gimmick_def.is_empty() and _gimmick_next_idx < _gimmick_times.size():
			var next_g_ms := float(_gimmick_times[_gimmick_next_idx])
			if song_ms >= next_g_ms:
				_gimmick_next_idx += 1
				_gimmick_warn_idx = maxi(_gimmick_warn_idx, _gimmick_next_idx)
				_trigger_boss_gimmick()
			elif song_ms >= next_g_ms - 3500.0:
				if _gimmick_warn_idx <= _gimmick_next_idx:
					_gimmick_warn_idx = _gimmick_next_idx + 1
					_gimmick_warn_active = true
					Game.play_sfx("warning", -4.0)
				_show_gimmick_warning((next_g_ms - song_ms) / 1000.0)
		if _gimmick_time_left > 0.0:
			_gimmick_time_left -= song_dt
			if _gimmick_time_left <= 0.0:
				_end_boss_gimmick(true)
		_last_second = second
	for lane in _flash.keys():
		_flash[lane][0] -= delta
		if _flash[lane][0] <= 0.0:
			_flash.erase(lane)
	if _speed_toast_timer > 0.0:
		_speed_toast_timer = maxf(0.0, _speed_toast_timer - delta)
		if _speed_toast_timer <= 0.0:
			_speed_toast.hide()
	if _phase_toast_timer > 0.0:
		_phase_toast_timer = maxf(0.0, _phase_toast_timer - delta)
		if _phase_toast_timer <= 0.0 and _phase_toast:
			_phase_toast.hide()
	for ei in range(_hit_errors.size() - 1, -1, -1):
		_hit_errors[ei][1] += delta
		if _hit_errors[ei][1] >= 2.2:
			_hit_errors.remove_at(ei)
	_rush_flash = maxf(0.0, _rush_flash - delta)
	_tick_impact(delta)
	if _miss_fx_timer > 0.0:
		_miss_fx_timer = maxf(0.0, _miss_fx_timer - delta)
		var miss_t := _miss_fx_timer / 0.18
		var ab_scale := 2.4 if PluginBridge.has_lit() else 0.45
		PluginBridge.set_fx(_post_fx, "aberration", ab_scale * miss_t)
		var low_hp := (player_hp / maxf(player_max_hp, 1.0)) < 0.35
		PluginBridge.set_fx(_post_fx, "glitch", 0.26 * miss_t if low_hp else 0.0)
	if _penalty_fx_timer > 0.0:
		_penalty_fx_timer = maxf(0.0, _penalty_fx_timer - delta)
		if _miss_fx_timer <= 0.0 and _motion_fx():
			var pen_t := _penalty_fx_timer / 0.20
			var ab_scale := 1.6 if PluginBridge.has_lit() else 0.30
			PluginBridge.set_fx(_post_fx, "aberration", ab_scale * pen_t)
	if is_instance_valid(_rush_liquid):
		var target_fill := 1.0 if rush_level == RUSH_MAX else clampf(rush_gauge / 100.0, 0.0, 1.0)
		_rush_fill_display = lerpf(_rush_fill_display, target_fill, minf(1.0, delta * 10.0))
		_rush_liquid.position.y = 504.0 - _rush_fill_display * 494.0
		var rcol := A.RED.lerp(A.GOLD, (rush_level - 1) / float(RUSH_MAX - 1))
		PluginBridge.set_prop(_rush_liquid, "color", Color(rcol, 0.46 if rush_level >= 2 else 0.34))
	_bg_redraw_acc += delta
	var hud_sig := Vector4(enemy_hp + _enemy_trail, player_hp + _player_trail, float(rush_level) + rush_gauge * 0.001 + (10.0 if _shield else 0.0), _player_hurt + _guard_flash + _penalty_flash + _gimmick_flash + _b12_phase_flash)
	if hud_sig != _last_hud_sig or _bg_redraw_acc >= 0.066:
		_last_hud_sig = hud_sig
		_bg_redraw_acc = 0.0
		queue_redraw()
	var use_alt := _should_use_alt_sprite()
	var anim := _enemy_anim_params(song_ms)
	var draw_key := Vector4(anim.x, _enemy_recoil, _enemy_flash, _enemy_lunge)
	var draw_extra := Vector3(anim.y, anim.z, anim.w)
	if draw_key != _enemy_draw_key or draw_extra != _enemy_draw_extra or _blow != _enemy_draw_blow or use_alt != _enemy_draw_alt:
		_enemy_draw_key = draw_key
		_enemy_draw_extra = draw_extra
		_enemy_draw_blow = _blow
		_enemy_draw_alt = use_alt
		_enemy.queue_redraw()
	var fx_active := not _flash.is_empty() or not _sparks.is_empty() or not _enemy_hits.is_empty() or not _hit_errors.is_empty() or rush_level >= 2 or GameState.lane_cover > 0.01 or GameState.show_hit_error
	if fx_active or _fx_dirty:
		_fx_dirty = fx_active
		_fx.queue_redraw()


## 맞고 때리는 반응을 원래 자리로 되돌린다
func _tick_impact(delta: float) -> void:
	_enemy_recoil = move_toward(_enemy_recoil, 0.0, delta / 0.16)
	_enemy_flash = move_toward(_enemy_flash, 0.0, delta / 0.14)
	_enemy_lunge = move_toward(_enemy_lunge, 0.0, delta / 0.22)
	_player_hurt = move_toward(_player_hurt, 0.0, delta / 0.3)
	_guard_flash = move_toward(_guard_flash, 0.0, delta / 0.45)
	_penalty_flash = move_toward(_penalty_flash, 0.0, delta / 0.45)
	_gimmick_flash = move_toward(_gimmick_flash, 0.0, delta / 0.65)
	_b12_phase_flash = move_toward(_b12_phase_flash, 0.0, delta / 0.9)
	var follow := 1.0 - exp(-5.0 * delta)
	_enemy_trail = maxf(enemy_hp / maxf(enemy_max_hp, 1.0), lerpf(_enemy_trail, enemy_hp / maxf(enemy_max_hp, 1.0), follow))
	_player_trail = maxf(player_hp / maxf(player_max_hp, 1.0), lerpf(_player_trail, player_hp / maxf(player_max_hp, 1.0), follow))
	if _blow > 0.0:
		_blow += delta
	for hi in range(_enemy_hits.size() - 1, -1, -1):
		_enemy_hits[hi][1] -= delta
		if _enemy_hits[hi][1] <= 0.0:
			_enemy_hits.remove_at(hi)
	for si in range(_sparks.size() - 1, -1, -1):
		_sparks[si][1].y += 900.0 * delta
		_sparks[si][0] += _sparks[si][1] * delta
		_sparks[si][2] -= delta
		if _sparks[si][2] <= 0.0:
			_sparks.remove_at(si)
	_hold_spark_timer -= delta
	if _hold_spark_timer <= 0.0:
		_hold_spark_timer = 0.06
		for lane in _key_count:
			if not _ended and playfield.is_lane_holding(lane):
				_spawn_sparks(lane, Color(1.0, 0.85, 0.4), 1)


func _spawn_sparks(lane: int, color: Color, count: int) -> void:
	var w := _lane_width / maxi(_key_count, 1)
	for i in count:
		if _sparks.size() >= MAX_SPARKS:
			_sparks.pop_front()
		_sparks.append([
			Vector2(_lane_x + (lane + randf_range(0.25, 0.75)) * w, playfield.judge_y - 4.0),
			Vector2(randf_range(-110.0, 110.0), randf_range(-330.0, -160.0)), randf_range(0.2, 0.36), color])


## 다른 창으로 넘어가면 키 입력이 들어오지 않으므로 바로 멈춘다
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		_open_pause()


## 곡, 노트, 판정을 함께 멈추고 메뉴를 연다. 다시 시작하려고 세는 중이면 메뉴로 돌아간다
func _open_pause() -> void:
	if _ended or (_paused and _resume_time <= 0.0):
		return
	_paused = true
	_resume_time = 0.0
	_resume_label.hide()
	playfield.set_paused(true)
	_pause_layer = CanvasLayer.new()
	add_child(_pause_layer)
	Ui.push_layer(_pause_layer, 30)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.06, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_layer.add_child(dim)
	var v := Ui.make_panel(_pause_layer, Rect2(440, 210, 400, 300), "일시정지")
	_pause_list = Ui.item_list(["계속하기", "처음부터 다시  [F5]", "포기하고 나가기"])
	if _broadcast:
		_pause_list.set_item_disabled(1, true)
		_pause_list.set_item_text(1, "원라이프 · 재시작 불가")
	v.add_child(_pause_list)
	v.add_child(Ui.hint_bar([
		[["move_up", "move_down"], "선택", "↑↓"],
		["interact", "확인", "Z"],
		["key/esc", "계속", "ESC"],
	], 15, A.INK_MUTED))
	_pause_list.grab_focus()
	Game.play_sfx("cursor", -4.0)


func _close_pause_menu() -> void:
	if is_instance_valid(_pause_layer):
		_pause_layer.queue_free()
	_pause_layer = null
	_pause_list = null


func _close_pause() -> void:
	_paused = false
	_resume_time = 0.0
	if _resume_label:
		_resume_label.hide()
	_close_pause_menu()


## 메뉴를 닫고 숫자를 센 뒤 이어 한다. 손을 키에 올릴 시간을 준다
func _start_resume() -> void:
	_close_pause_menu()
	_resume_time = RESUME_COUNT
	_resume_label.text = "%d" % ceili(_resume_time)
	_resume_label.show()


func _tick_resume(delta: float) -> void:
	var before := ceili(_resume_time)
	_resume_time = maxf(0.0, _resume_time - delta)
	if _resume_time <= 0.0:
		_close_pause()
		playfield.set_paused(false)
	elif ceili(_resume_time) != before:
		_resume_label.text = "%d" % ceili(_resume_time)
		Game.play_sfx("cursor", -4.0)


func _leave(result: String) -> void:
	_ended = true
	_close_pause()
	_end_boss_gimmick()
	_stop_support()
	_disconnect_audience()
	Audience.end_battle()
	playfield.stop()
	finished.emit(result)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if _broadcast and event is InputEventKey and event.pressed and event.keycode in [KEY_F5, KEY_BACKSPACE]:
		get_viewport().set_input_as_handled()
		return
	if _paused:
		var key: Key = event.keycode if event is InputEventKey and event.pressed else KEY_NONE
		if key == KEY_F5:
			get_viewport().set_input_as_handled()
			Game.play_sfx("confirm", -3.0)
			_leave("retry")
		elif _resume_time > 0.0:
			# 세는 동안에는 레인 키(X 등)를 미리 눌러 두므로 ESC만 받는다
			if key == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				_open_pause()
		elif key == KEY_ESCAPE or event.is_action_pressed("cancel"):
			get_viewport().set_input_as_handled()
			Game.play_sfx("cancel", -3.0)
			_start_resume()
		elif event.is_action_pressed("interact"):
			get_viewport().set_input_as_handled()
			var idx: int = _pause_list.get_selected_items()[0] if not _pause_list.get_selected_items().is_empty() else 0
			Game.play_sfx("confirm", -3.0)
			match idx:
				0: _start_resume()
				1: _leave("retry")
				2: _leave("quit")
		return

	if _result != "":
		var retry: bool = _can_retry and event is InputEventKey and event.pressed and event.keycode == KEY_F5
		if retry or event.is_action_pressed("interact"):
			get_viewport().set_input_as_handled()
			var outcome := "retry" if retry else _result
			_result = ""
			finished.emit(outcome)
		return

	if not _ended and event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_1, KEY_F3, KEY_MINUS:
				get_viewport().set_input_as_handled()
				_adjust_live_speed(-1)
			KEY_2, KEY_F4, KEY_EQUAL:
				get_viewport().set_input_as_handled()
				_adjust_live_speed(1)
			KEY_F5, KEY_BACKSPACE:
				get_viewport().set_input_as_handled()
				Game.play_sfx("confirm", -3.0)
				_leave("retry")
			KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				_open_pause()


func _level_up_rush() -> void:
	if rush_level >= RUSH_MAX:
		return
	rush_level += 1
	_best_rush = maxi(_best_rush, rush_level)
	_rush_flash = 0.6
	if _player_hurt <= 0.05:
		_enemy_flash = 0.75
	_pop(_rush, 1.7, 0.22)
	Game.play_sfx("rush_up", -3.0)
	PluginBridge.splash_liquid(_rush_liquid, 0.5, -9.0)
	if rush_level == RUSH_MAX:
		_shield = true
		_guard_flash = maxf(_guard_flash, 0.55)
		_play_live2d_cutin("remilia", "cheer", "RUSH x5!", "한 번은 막아 드릴게요.", A.GOLD)


func _add_rush_gauge(amount: float) -> void:
	rush_gauge += amount
	if rush_gauge >= 100.0:
		rush_gauge = 0.0
		_level_up_rush()


func _on_judged(judge: String, accuracy: float, lane: int) -> void:
	if _ended:
		return
	counts[judge] += 1
	_judged_count += 1
	_accuracy_sum += accuracy

	var ks_db := linear_to_db(maxf(GameState.keysound_volume, 0.001)) - 4.0
	var err_ms := 0.0
	var has_err := false
	if playfield.has_method("get_last_hit_error_ms") and accuracy > 0.0:
		err_ms = float(playfield.call("get_last_hit_error_ms"))
		has_err = not is_nan(err_ms) # MISS 등 오차가 없는 판정은 NaN
	if has_err:
		_hit_errors.append([err_ms, 0.0])
		if _hit_errors.size() > 28:
			_hit_errors.pop_front()
		_indicator_ema = lerpf(_indicator_ema, err_ms, 0.35)
		if absf(err_ms) > 20.0:
			if err_ms < 0.0:
				fast_count += 1
			else:
				slow_count += 1

	var vfx_key := "hit_miss"
	if accuracy > 0.0:
		vfx_key = "hit_perfect" if judge == "PERFECT" else "hit_great"
		if GameState.keysound_volume > 0.01:
			_play_hit_sound(vfx_key, ks_db)
		combo += 1
		max_combo = maxi(max_combo, combo)
		if accuracy >= 1.0:
			_full_rate_count += 1
		if not _active_gimmick.is_empty():
			_gimmick_hits += 1
		var break_mult := float(_active_gimmick.get("break_mult", 1.0))
		if rush_level >= 2:
			_combo_bonus_sum += accuracy * float(rush_level - 1) * 0.012 * _combo_mult * break_mult
		if _enemy_hp_penalty > 0.0 and (judge == "PERFECT" or judge == "GREAT"):
			var chip := 0.20 * (1.0 + float(rush_level - 1) * 0.25) * break_mult
			_enemy_hp_penalty = maxf(0.0, _enemy_hp_penalty - chip)
		if judge == "PERFECT":
			if "heal" in options:
				player_hp = minf(player_max_hp, player_hp + player_max_hp * 0.005)
			var g_heal := float(_active_gimmick.get("perfect_heal", 0.0))
			if g_heal > 0.0:
				player_hp = minf(player_max_hp, player_hp + g_heal)
			var g_bonus_p := int(_active_gimmick.get("perfect_bonus_p", 0))
			if g_bonus_p > 0 and _gimmick_bonus_p < MAX_GIMMICK_BONUS_P:
				_gimmick_bonus_p = mini(MAX_GIMMICK_BONUS_P, _gimmick_bonus_p + g_bonus_p)
				if _gimmick_banner and _gimmick_banner.visible:
					_gimmick_banner.text = "⚡ %s — 정밀 판정 · +%d/%dP" % [String(_active_gimmick.get("name", "")), _gimmick_bonus_p, MAX_GIMMICK_BONUS_P]
		if combo > 0 and combo % COMBO_MILESTONE == 0:
			if "combo" in options:
				_enemy_hp_penalty = maxf(-6.0, _enemy_hp_penalty - 2.0)
				_enemy_flash = maxf(_enemy_flash, 0.9)
				_enemy_recoil = maxf(_enemy_recoil, 0.95)
				for _bi in 2:
					if _enemy_hits.size() >= 6:
						_enemy_hits.pop_front()
					_enemy_hits.append([Vector2(randf_range(-40.0, 40.0), randf_range(-44.0, 44.0)), 0.24, "hit_perfect"])
				Game.play_sfx("rush_up", -6.0)
			if "heal" in options:
				player_hp = minf(player_max_hp, player_hp + player_max_hp * 0.02)
		var rush_mult := (1.35 if "combo" in options else 1.0) * (1.15 if "fade" in options else 1.0)
		rush_mult *= float(_active_gimmick.get("rush_mult", 1.0))
		if judge == "PERFECT":
			rush_mult *= float(_active_gimmick.get("perfect_rush_mult", 1.0))
		_add_rush_gauge(accuracy * RUSH_GAIN * rush_mult)
		if judge == "PERFECT":
			PluginBridge.splash_liquid(_rush_liquid, randf_range(0.25, 0.75), -4.0)
		_hit_enemy(vfx_key, accuracy)
		_spawn_sparks(lane, _rate_color(accuracy), 6 if judge == "PERFECT" else 3)
	else:
		if GameState.keysound_volume > 0.01:
			_play_hit_sound("hit_miss", ks_db)
		if not _active_gimmick.is_empty():
			_gimmick_misses += 1
		combo = 0
		rush_level = 1
		rush_gauge = 0.0
		_enemy_recoil = 0.0
		_enemy_flash = 0.0
		_enemy_hits.clear()
		if _shield:
			_shield = false
			_guard_flash = 1.0
			Game.play_sfx("puzzle_ok", -4.0)
		else:
			var atk_mult := float(_active_gimmick.get("attack_mult", 1.0))
			var extra_dmg := float(_active_gimmick.get("miss_extra_dmg", 0.0))
			var tough_mult := 0.8 if "tough" in options else 1.0
			var miss_dmg := (enemy_attack * atk_mult + extra_dmg) * tough_mult
			player_hp -= miss_dmg
			if "onelife" in options:
				player_hp = 0.0
			if _is_practice():
				player_hp = maxf(1.0, player_hp)
			_miss_fx_timer = 0.18
			if miss_dmg > 0.0:
				_enemy_lunge = 1.0
				_player_hurt = 1.0
	_update_stats()
	_show_judge(accuracy, err_ms, has_err)
	_flash[lane] = [HIT_FX_TIME, _rate_color(accuracy), vfx_key]
	_show_combo()
	PluginBridge.set_fx(_post_fx, "bloom", clampf(0.16 + float(rush_level - 1) * 0.08 + minf(0.10, float(combo) * 0.0008), 0.14, 0.42))

	if player_hp <= 0.0 and not _is_practice():
		_finish("lose")


func _hit_enemy(vfx_key: String, accuracy: float) -> void:
	if _player_hurt > 0.05:
		return
	_enemy_recoil = maxf(_enemy_recoil, 0.45 + 0.4 * accuracy)
	_enemy_flash = maxf(_enemy_flash, 0.28 * accuracy)
	if _enemy_hits.size() >= 6:
		_enemy_hits.pop_front()
	_enemy_hits.append([Vector2(randf_range(-52.0, 52.0), randf_range(-60.0, 56.0)), 0.18, vfx_key])


func _show_combo() -> void:
	if not combo_label.visible:
		return
	combo_label.text = "%d" % combo if combo >= 2 else ""
	if combo < 2:
		return
	var milestone := combo % COMBO_MILESTONE == 0
	combo_label.add_theme_color_override("font_color", A.GOLD if milestone else Color(1, 1, 1, 0.55))
	if milestone:
		_rush_flash = maxf(_rush_flash, 0.6)
	if _combo_tween:
		_combo_tween.kill()
	_combo_tween = _pop(combo_label, 1.6 if milestone else 1.14, 0.3 if milestone else 0.09)


func _pop(label: Label, from: float, time: float) -> Tween:
	label.scale = Vector2.ONE * from
	var tween := create_tween()
	tween.tween_property(label, "scale", Vector2.ONE, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return tween


func _show_judge(rate: float, _err_ms := 0.0, _has_err := false) -> void:
	if not judge_label.visible:
		return
	judge_label.text = "MISS" if rate <= 0.0 else "%d%%" % roundi(rate * 100.0)
	judge_label.add_theme_color_override("font_color", _rate_color(rate))
	if _judge_tween:
		_judge_tween.kill()
	judge_label.scale = Vector2(1.35, 1.35)
	judge_label.modulate.a = 1.0
	_judge_tween = create_tween()
	_judge_tween.tween_property(judge_label, "scale", Vector2.ONE, 0.08)
	_judge_tween.tween_interval(0.35)
	_judge_tween.tween_property(judge_label, "modulate:a", 0.0, 0.2)


func _rate_color(rate: float) -> Color:
	if rate >= 1.0:
		return Color(1.0, 0.35, 0.45) # 스칼렛
	if rate >= 0.8:
		return Color(1.0, 0.85, 0.4)
	if rate > 0.0:
		return Color(0.6, 0.85, 1.0)
	return Color(0.55, 0.55, 0.6)


## 결과 등급
func rank_of(rate: float) -> String:
	for r in [[99.0, "S+"], [97.0, "S"], [93.0, "A"], [85.0, "B"], [75.0, "C"]]:
		if rate >= r[0]:
			return r[1]
	return "D"


func _on_chart_finished() -> void:
	# 자유곡은 마지막 노트 이후에도 원곡의 잔향이 끝날 때까지 재생한다.
	if not _playing_outro and def.get("duration_ms", 0) > 0 and playfield.get_song_time_ms() + playfield.offset_ms < _length_ms:
		_playing_outro = true
		return
	if not _ended:
		_recompute_enemy_hp(true)
		var effective_acc := _effective_accuracy()
		var acc_ok := get_accuracy() >= _clear_acc or effective_acc >= _clear_acc
		var cleared: bool = not def.get("forced_loss", false) and acc_ok and enemy_hp <= 0.0
		_finish("win" if cleared else "lose")


func get_accuracy() -> float:
	return _accuracy_sum / maxi(_judged_count, 1) * 100.0


func _finish(result: String) -> void:
	_ended = true
	_won_battle = result == "win"
	if is_instance_valid(_intro_panel):
		_intro_panel.hide()
		_intro_done = true
	if _phase_toast:
		_phase_toast.hide()
		_phase_toast_timer = 0.0
	_close_pause()
	_end_boss_gimmick()
	_stop_support()
	_disconnect_audience()
	Audience.end_battle()
	if result == "win":
		enemy_hp = 0.0
		_enemy_hp.text = "클리어  ·  HP 0%"
	else:
		_recompute_enemy_hp(player_hp > 0.0)
	enemy_hp = maxf(enemy_hp, 0.0)
	player_hp = maxf(player_hp, 0.0)
	playfield.stop()
	judge_label.hide()
	combo_label.hide()
	var id: String = def.get("id", def.get("replay_id", ""))
	var previous: float = GameState.records.get(id, 0.0)
	var points := 0
	var bonus_p := 0
	if result == "win" and not _is_practice():
		points = Game.record_win(def, 0.0 if playfield.auto_play else get_accuracy(), get_battle_summary().medal)
		if def.has("id") and not playfield.auto_play and _gimmick_bonus_p > 0:
			bonus_p = _gimmick_bonus_p
			GameState.points += bonus_p
	_build_result(result == "win", points, previous, bonus_p)
	if result == "win" or player_hp <= 0.0:
		_blow_on_enemy = result == "win"
		_blow = 0.001
		Game.play_sfx("finish_blow" if _blow_on_enemy else "damage", -1.0)
		if _blow_on_enemy:
			_play_live2d_cutin("remilia", "cheer", "클리어", song_label.text, A.RED)
		await get_tree().create_timer(BLOW_TIME).timeout
	Game.play_sfx("battle_win" if result == "win" else "battle_lose", -2.0)
	result_label.show()
	# 마지막으로 누른 키가 바로 결과창을 넘기지 않도록 잠깐 기다린다.
	await get_tree().create_timer(0.5).timeout
	_result = result


## 결과가 확정된 뒤 한 번만 만든다. 프롤로그와 중도 탈락은 완주 기록과 구분한다.
func _build_result(won: bool, points: int, previous: float, bonus_p := 0) -> void:
	var prologue: bool = def.get("forced_loss", false)
	var practice := _is_practice()
	var accuracy := get_accuracy()
	var accent := A.GOLD if prologue else (A.MINT if won else A.RED)
	var title := "클리어!" if won else ("체력 소진" if player_hp <= 0.0 else "목표 정확도 미달")
	var tip := ""
	if prologue:
		title = "첫 대결 종료"
		tip = "첫판 상대가 REMILIA였다. 블랙박스에 빨간 불이 들어와 있다."
	elif practice:
		title = "연습 완료"
		accent = A.MINT
		tip = "PRACTICE 모드는 기록과 보상에 반영되지 않습니다."
	elif not won:
		if player_hp <= 0.0:
			tip = "곡 진행률 %.0f%%   ·   체력을 남기고 끝까지 연주하세요." % (_progress * 100)
			if _broadcast:
				tip = "원라이프 종료! 방어막이 없을 때 MISS가 나면 방송이 끝납니다."
			elif "onelife" in options:
				tip = "원라이프는 MISS 한 번에 종료됩니다. 메뉴에서 옵션을 해제할 수 있어요."
		elif accuracy >= _clear_acc and enemy_hp > 0.0:
			tip = "후원 회복으로 보스 체력이 %d%% 남았습니다. 높은 RUSH로 체력을 깎아 보세요." % ceili(enemy_hp)
		else:
			tip = "목표까지 %.2f%%p 남았습니다." % maxf(0.0, _clear_acc - accuracy)
		if slow_count > fast_count * 2 and slow_count >= 10:
			tip += "  조금 더 일찍 눌러 보세요."
		elif fast_count > slow_count * 2 and fast_count >= 10:
			tip += "  조금 더 늦게 눌러 보세요."
	elif not _request_id.is_empty():
		var stars := Requests.grade(_request_id, get_battle_summary())
		var gain := maxi(0, stars - Requests.stars(_request_id))
		tip = "신청곡  %s   ·   %s" % ["★★" if stars == 2 else "★☆", Requests.target(_request_id)]
		if gain > 0:
			tip += "    +%d P" % (gain * Requests.STAR_POINTS)
		if playfield.auto_play:
			tip = "AUTO 관람 완료  ·  직접 연주하면 별을 받을 수 있어요."
	elif playfield.auto_play:
		tip = "AUTO로 클리어했습니다. 직접 연주한 최고 기록은 유지됩니다."
	elif def.has("id") or def.has("replay_id"):
		if previous <= 0.0:
			tip = "첫 기록을 남겼다. 사돌 마을 주크박스에서 다시 칠 수 있다."
		elif accuracy > previous:
			tip = "최고 기록 갱신!    %.2f%%  →  %.2f%%    (+%.2f%%p)" % [previous, accuracy, accuracy - previous]
		else:
			tip = "최고 기록  %.2f%%" % previous
	else:
		tip = "연습 완료!  자유 연주는 스토리 기록에 남지 않습니다."

	var frame := A.make_pixel_box(A.SURFACE, accent, 3)
	frame.content_margin_left = 30
	frame.content_margin_top = 19
	result_label.add_theme_stylebox_override("normal", frame)
	result_label.add_theme_color_override("font_color", accent)
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	result_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	var title_suffix := ""
	if playfield.auto_play:
		title_suffix += "   AUTO"
	if practice:
		title_suffix += "   PRACTICE"
	result_label.text = title + title_suffix
	A.text(result_label, song_label.text, Rect2(408, 16, 422, 44), 24, A.INK, HORIZONTAL_ALIGNMENT_RIGHT)
	var rank := A.text(result_label, rank_of(accuracy), Rect2(30, 82, 144, 104), 64, A.BG_SHADOW, HORIZONTAL_ALIGNMENT_CENTER)
	rank.add_theme_stylebox_override("normal", A.make_stamp(accent))
	A.text(result_label, "%.2f%%" % accuracy, Rect2(202, 74, 330, 72), 50)
	var goal := "프롤로그" if prologue else ("연습 모드" if practice else "목표 정확도  %.0f%%" % _clear_acc)
	A.text(result_label, goal, Rect2(205, 148, 320, 36), 19, A.INK_MUTED)
	var badge := ""
	if won and not playfield.auto_play and not practice and counts["MISS"] == 0 and _judged_count > 0:
		badge = "PERFECT PLAY" if _full_rate_count == _judged_count else "FULL COMBO"
	A.text(result_label, badge, Rect2(535, 86, 295, 48), 28, A.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	if points > 0 and bonus_p > 0:
		A.text(result_label, "+%d P (보너스 +%dP)" % [points + bonus_p, bonus_p], Rect2(505, 142, 325, 38), 20, A.MINT, HORIZONTAL_ALIGNMENT_RIGHT)
	elif points > 0:
		A.text(result_label, "+%d P" % points, Rect2(535, 142, 295, 38), 23, A.MINT, HORIZONTAL_ALIGNMENT_RIGHT)
	elif bonus_p > 0:
		A.text(result_label, "+%d P (기믹 보너스)" % bonus_p, Rect2(505, 142, 325, 38), 20, A.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)

	var judgments := ["PERFECT", "GREAT", "GOOD", "MISS"]
	for index in judgments.size():
		var judge: String = judgments[index]
		var x := 30 + index * 202
		var ink: Color = [A.GOLD, A.MINT, A.INK, A.RED][index]
		var value := A.text(result_label, str(counts[judge]), Rect2(x, 212, 194, 84), 31, A.INK, HORIZONTAL_ALIGNMENT_CENTER)
		var box := A.make_stamp(A.SURFACE_ALT)
		box.content_margin_top = 28
		value.add_theme_stylebox_override("normal", box)
		A.text(result_label, judge, Rect2(x, 216, 194, 32), 16, ink, HORIZONTAL_ALIGNMENT_CENTER)
	var stats := "MAX COMBO  %d       RUSH  x%d" % [max_combo, _best_rush]
	A.text(result_label, stats, Rect2(30, 304, 440, 48), 20)
	if not playfield.auto_play:
		A.text(result_label, "FAST  %d      SLOW  %d" % [fast_count, slow_count], Rect2(470, 304, 360, 48), 19, A.INK_MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	A.text(result_label, tip, Rect2(30, 362, 800, 50), 18, A.GOLD)
	_can_retry = not _broadcast and not prologue and (not won or def.has("replay_id") or practice)
	var proceed := "재도전 / AUTO / 나가기" if not won and not prologue and not practice and def.has("id") else "계속"
	var hints := ("[F5] 다시 도전      " if _can_retry else "") + "[Z] " + proceed
	if badge == "PERFECT PLAY":
		A.text(result_label, "ㄷㄷㄴㄲ", Rect2(30, 424, 180, 44), 26, A.RED)
	A.text(result_label, hints, Rect2(30, 424, 800, 44), 20, A.INK, HORIZONTAL_ALIGNMENT_RIGHT)


func _show_error(message: String) -> void:
	_ended = true
	judge_label.hide()
	combo_label.hide()
	result_label.text = "채보를 불러오지 못했어요.\n\n%s\n\n[Z] 돌아가기" % message
	result_label.show()
	_result = "quit"


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), A.BASE)
	# 레인과 판정 이펙트는 네이티브 코어의 레인 폭(최대 100px)에 맞춘다.
	draw_rect(Rect2(_lane_x - 6, 0, _lane_width + 12, 720), A.BORDER)
	for i in 45:
		draw_rect(Rect2(_lane_x - 18, i * 16, 6, 10), A.CRIMSON if i % 4 == 0 else A.BORDER)
	for rect in [Rect2(656, 26, 576, 114), Rect2(656, 156, 576, 360), Rect2(656, 524, 576, 150)]:
		draw_rect(rect, A.SURFACE)
		draw_rect(rect, A.BORDER, false, 2)
	draw_rect(Rect2(656, 135, 576 * _progress, 5), A.GOLD)
	if _stage:
		draw_texture_rect(_stage, Rect2(658, 158, 572, 272), false)
		# BGA Dim 오버레이로 노트·캐릭터 시인성 확보
		if GameState.bga_dim > 0.01:
			draw_rect(Rect2(658, 158, 572, 272), Color(0.04, 0.02, 0.08, GameState.bga_dim * 0.72))
	if bool(_active_gimmick.get("stage_spotlight", false)) and _motion_fx():
		# 쇼타임 앙코르: 스테이지 중앙 스포트라이트 (레인 영역에는 영향 없음)
		var pulse := 0.14 + 0.06 * sin(Time.get_ticks_msec() / 160.0)
		draw_colored_polygon(PackedVector2Array([
			Vector2(900, 158),
			Vector2(988, 158),
			Vector2(1140, 430),
			Vector2(748, 430),
		]), Color(1.0, 0.52, 0.74, pulse))
	if _b12_phase >= 1 and _motion_fx():
		var p_pulse := 0.55 + 0.35 * sin(Time.get_ticks_msec() / 220.0)
		var rim_col := A.GOLD.lerp(A.CRIMSON, 0.45) if _b12_phase >= 2 else A.CRIMSON
		draw_rect(Rect2(656, 156, 576, 360), Color(rim_col, clampf(0.42 * p_pulse + _b12_phase_flash * 0.5, 0.0, 1.0)), false, 4)
	if _penalty_flash > 0.0 and _motion_fx():
		draw_rect(Rect2(656, 156, 576, 360), Color(A.CRIMSON, _penalty_flash * 0.8), false, 4)
	if _gimmick_flash > 0.0 and _motion_fx():
		var gcol := Color(String(_gimmick_def.get("color", "#ffd74b")))
		draw_rect(Rect2(656, 156, 576, 360), Color(gcol, _gimmick_flash * 0.9), false, 4)
	_draw_bar(Vector2(676, 480), 536, enemy_hp / maxf(enemy_max_hp, 1.0), _enemy_trail, A.RED)
	var hurt_x := roundf(sin(_player_hurt * 28.0) * 6.0 * _player_hurt) if _motion_fx() else 0.0
	_draw_bar(Vector2(676 + hurt_x, 574), 536, player_hp / maxf(player_max_hp, 1.0), _player_trail, A.MINT)
	if _guard_flash > 0.0:
		draw_rect(Rect2(656, 524, 576, 150), Color(A.MINT, _guard_flash), false, 4)
	elif _player_hurt > 0.0:
		draw_rect(Rect2(656, 524, 576, 150), Color(A.RED, _player_hurt), false, 4)
	elif _shield:
		draw_rect(Rect2(656, 524, 576, 150), Color(A.MINT, 0.55), false, 2)
	draw_rect(Rect2(676, 608, 536, 2), A.BORDER)
	A.draw_quill(self, Vector2(586, 38))
	var rush_color := A.RED.lerp(A.GOLD, (rush_level - 1) / float(RUSH_MAX - 1))
	for i in 50:
		var filled := rush_level == RUSH_MAX or i * 2 < rush_gauge
		draw_rect(Rect2(588, 592 - i * 10, 20, 8), rush_color if filled else A.BORDER)


## 화면 효과를 끄면 번쩍임과 흔들림도 뺀다
func _motion_fx() -> bool:
	return GameState.post_fx_mode != GameState.POST_FX_OFF


func _should_use_alt_sprite() -> bool:
	return _sprite_alt != null and (_enemy_lunge > 0.05 or enemy_hp < enemy_max_hp * 0.5 or rush_level >= 3)


## x=bob, y=intro_x, z=stretch_step, w=victory_hop
func _enemy_anim_params(song_ms: float) -> Vector4:
	if not _motion_fx():
		return Vector4(0.0, 0.0, 0.0, 0.0)
	var beat_sec := 60.0 / maxf(_bpm, 40.0)
	var phase := maxf(0.0, song_ms / 1000.0) / beat_sec
	var wave := sin(phase * TAU)
	var bob := roundf(wave * 3.5)
	var stretch_step := roundf(wave * 10.0) / 10.0
	var intro_x := 0.0
	if song_ms < 0.0 and not _ended:
		var lead_in := maxf(500.0, float(playfield.get("lead_in_ms"))) if ("lead_in_ms" in playfield) else 2000.0
		var slide_t := clampf((song_ms + lead_in) / 550.0, 0.0, 1.0)
		intro_x = roundf((1.0 - ease(slide_t, 0.35)) * 120.0)
	var hop := 0.0
	if _ended and not _blow_on_enemy:
		hop = roundf(absf(sin(Time.get_ticks_msec() / 220.0)) * 8.0)
	return Vector4(bob, intro_x, stretch_step, hop)


func _draw_enemy() -> void:
	var song_ms := playfield.get_song_time_ms() if is_instance_valid(playfield) else 0.0
	var anim := _enemy_anim_params(song_ms)
	var offset := Vector2(anim.y, -anim.x - anim.w)
	var flash := _enemy_flash
	var tint := Color.WHITE
	var squash := 1.0 - anim.z * 0.022
	var stretch := 1.0 + anim.z * 0.026
	if _blow > 0.0 and _blow_on_enemy:
		# 하얗게 굳었다가 떨면서 밀려나고 어두워진다
		var t := clampf((_blow - 0.12) / 0.4, 0.0, 1.0)
		flash = 1.0 - t
		offset = Vector2(sin(_blow * 90.0) * 7.0 * (1.0 - t) + 26.0 * t, 14.0 * t)
		tint = Color.WHITE.lerp(Color(0.42, 0.36, 0.5), t)
		squash = 1.0
		stretch = 1.0
	elif _motion_fx():
		offset += Vector2(12.0 * _enemy_recoil * _enemy_recoil - 34.0 * sin(_enemy_lunge * PI), 10.0 * sin(_enemy_lunge * PI))
	offset = offset.round()
	_enemy.modulate = tint
	_enemy.material.set_shader_parameter("flash", flash if _motion_fx() else 0.0)
	var use_alt := _should_use_alt_sprite()
	var tex := _sprite_alt if use_alt else _sprite
	if _enemy_id == "noodle_master" and use_alt and _motion_fx() and _blow <= 0.0:
		var glow_r := 92.0 + 6.0 * anim.z
		_enemy.draw_circle(Vector2(944, 298) + offset, glow_r, Color(1.0, 0.86, 0.40, 0.16))
		_enemy.draw_circle(Vector2(944, 298) + offset, glow_r * 0.72, Color(1.0, 0.94, 0.65, 0.14))
	if tex:
		var draw_w := roundf(256.0 * squash)
		var draw_h := roundf(256.0 * stretch)
		var draw_pos := Vector2(944.0 - draw_w * 0.5, 421.0 - draw_h) + offset
		_enemy.draw_texture_rect(tex, Rect2(draw_pos, Vector2(draw_w, draw_h)), false)
	else:
		Cast.draw_person(_enemy, enemy_look, Vector2i.DOWN, 3.4, -offset.y, Vector2(944 + offset.x, 318))


func _draw_fx() -> void:
	var w := _lane_width / maxi(_key_count, 1)
	# SUDDEN+ 레인 커버 (상단 셔터)
	if GameState.lane_cover > 0.01:
		var cover_h := playfield.judge_y * GameState.lane_cover
		_fx.draw_rect(Rect2(_lane_x, 0, _lane_width, cover_h), Color(0.06, 0.04, 0.10, 0.96))
		_fx.draw_rect(Rect2(_lane_x, cover_h - 4, _lane_width, 4), A.CRIMSON)

	# 판정선 히트 플래시 + 픽셀아트 VFX 히트 버스트
	for lane in _flash:
		var t: float = clampf(float(_flash[lane][0]) / HIT_FX_TIME, 0.0, 1.0)
		var c: Color = _flash[lane][1]
		var vfx_key: String = _flash[lane][2]
		var cx := _lane_x + (float(lane) + 0.5) * w
		_fx.draw_rect(Rect2(_lane_x + lane * w, playfield.judge_y - 38, w, 76), Color(c, 0.36 * t))
		var vtex: Texture2D = _vfx_textures.get(vfx_key, null)
		if vtex != null:
			# 치는 순간 확 퍼지고, 크기를 유지한 채 끝에서 사라진다
			var sz := (120.0 if vfx_key == "hit_perfect" else 96.0) * (1.0 - 0.5 * t * t * t)
			_fx.draw_texture_rect(vtex, Rect2(cx - sz * 0.5, playfield.judge_y - sz * 0.5, sz, sz), false, Color(1, 1, 1, minf(1.0, t * 1.8)))
	for lane in _key_count:
		if not _ended and playfield.is_lane_holding(lane):
			var glow: Texture2D = _vfx_textures.get("hit_great", null)
			var sz := 88.0 if Time.get_ticks_msec() / 60 % 2 == 0 else 72.0
			if glow != null:
				_fx.draw_texture_rect(glow, Rect2(_lane_x + (lane + 0.5) * w - sz * 0.5, playfield.judge_y - sz * 0.5, sz, sz), false, Color(1, 1, 1, 0.8))
	for s in _sparks:
		_fx.draw_rect(Rect2((s[0] / 2.0).round() * 2.0, Vector2(4, 4)), Color(s[3], clampf(s[2] / 0.12, 0.0, 1.0)))
	for h in _enemy_hits:
		var tex: Texture2D = _vfx_textures.get(h[2], null)
		if tex != null:
			var sz: float = 96.0 * (1.0 - 0.4 * h[1] / 0.18)
			_fx.draw_texture_rect(tex, Rect2(Vector2(944, 293) + h[0] - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false, Color(1, 1, 1, h[1] / 0.18))

	# 바형 FAST/SLOW 판정 인디케이터 (기본 위치: 콤보 바로 아래)
	if GameState.show_hit_error and not _ended:
		var bar_w := _lane_width * 0.78
		var bar_h := 10.0
		var bar_x := _lane_x + (_lane_width - bar_w) * 0.5
		var bar_y := clampf(combo_label.position.y + 84.0 + GameState.indicator_y_offset, 40.0, 680.0)
		# 외곽 프레임 및 배경 트랙
		_fx.draw_rect(Rect2(bar_x - 2, bar_y - 2, bar_w + 4, bar_h + 4), Color(0.05, 0.03, 0.09, 0.92))
		_fx.draw_rect(Rect2(bar_x, bar_y, bar_w, bar_h), Color(0.11, 0.08, 0.17, 0.90))
		# 색상 구간 (좌 FAST 청록 / 중앙 ±48ms PERFECT 금색 / 우 SLOW 진홍)
		var perfect_ms := PERFECT_WINDOW_MS * playfield.judge_scale
		var sweet_half := clampf((perfect_ms / 120.0) * (bar_w * 0.5), 4.0, bar_w * 0.45)
		var mid_x := bar_x + bar_w * 0.5
		_fx.draw_rect(Rect2(bar_x, bar_y + bar_h - 3.0, mid_x - sweet_half - bar_x, 3.0), Color(0.35, 0.85, 1.0, 0.65))
		_fx.draw_rect(Rect2(mid_x - sweet_half, bar_y + bar_h - 3.0, sweet_half * 2.0, 3.0), Color(A.GOLD, 0.85))
		_fx.draw_rect(Rect2(mid_x + sweet_half, bar_y + bar_h - 3.0, (bar_x + bar_w) - (mid_x + sweet_half), 3.0), Color(A.RED, 0.65))
		# 개별 판정 틱 (최근 기록일수록 선명)
		for e in _hit_errors:
			var raw_err := float(e[0])
			var err: float = clampf(raw_err / 120.0, -1.0, 1.0)
			var alpha: float = clampf(1.0 - float(e[1]) / 2.2, 0.0, 1.0)
			var mx := mid_x + err * (bar_w * 0.5)
			var col := A.GOLD if absf(raw_err) <= perfect_ms else (Color(0.45, 0.88, 1.0) if raw_err < 0.0 else A.RED)
			_fx.draw_rect(Rect2(mx - 1.5, bar_y - 1.0, 3.0, bar_h + 2.0), Color(col, alpha * 0.9))
		# 중앙 기준선
		_fx.draw_rect(Rect2(mid_x - 1.0, bar_y - 4.0, 2.0, bar_h + 8.0), Color(1.0, 0.95, 0.8, 0.95))
		# 최근 판정 평균을 가리키는 삼각형 바늘
		if not _hit_errors.is_empty():
			var ema_norm := clampf(_indicator_ema / 120.0, -1.0, 1.0)
			var px := mid_x + ema_norm * (bar_w * 0.5)
			var pcol := A.GOLD if absf(_indicator_ema) <= perfect_ms else (Color(0.45, 0.90, 1.0) if _indicator_ema < 0.0 else A.RED)
			_fx.draw_colored_polygon(PackedVector2Array([
				Vector2(px, bar_y - 1.0),
				Vector2(px - 5.0, bar_y - 8.0),
				Vector2(px + 5.0, bar_y - 8.0),
			]), pcol)

	if rush_level >= 2:
		var color := A.RED.lerp(A.GOLD, (rush_level - 2) / float(RUSH_MAX - 2))
		for x in [_lane_x - 6, _lane_x + _lane_width]:
			_fx.draw_rect(Rect2(x, 0, 6, 720), color.lightened(_rush_flash))


func _draw_bar(pos: Vector2, width: float, ratio: float, trail: float, color: Color) -> void:
	draw_rect(Rect2(pos, Vector2(width, 18)), A.BG_SHADOW)
	draw_rect(Rect2(pos, Vector2(roundf(width * clampf(trail, 0, 1)), 18)), A.INK)
	draw_rect(Rect2(pos, Vector2(roundf(width * clampf(ratio, 0, 1)), 18)), color)
	for i in range(1, 20):
		draw_rect(Rect2(pos + Vector2(roundf(width * i / 20), 0), Vector2(2, 18)), A.SURFACE)
