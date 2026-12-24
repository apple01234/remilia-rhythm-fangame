extends Node2D
## 리듬 전투의 게임 규칙(HP, 룰렛 옵션, 결과창) + DJMAX/EZ2ON 필수 플레이 요소
## (BGA Dim, SUDDEN+ 레인 커버, FAST/SLOW, Hit Error Bar, 실시간 배속 조절, 일시정지/빠른 재시작, VFX 히트 버스트).

signal finished(result: String)

const A = preload("res://scenes/ui/arcade_theme.gd")
const BASE_DAMAGE := 10.0
const PLAYER_MAX_HP := 100.0
## RUSH: 맞힐 때마다 게이지가 정확도 x RUSH_GAIN만큼 차고, 가득 차면 단계가 오른다 (최대 x5).
## 단계마다 피해 +15%. MISS가 나면 x1, 게이지 0으로 돌아간다.
const RUSH_GAIN := 4.0
const RUSH_MAX := 5
const RUSH_BONUS := 0.15

var _lane_x := 140.0
var _lane_width := 400.0
var _stage: Texture2D
var _sprite: Texture2D
var _accuracy: Label
var _rank_badge: Label
var _miss: Label
var _enemy_hp: Label
var _player_hp: Label
var _rush: Label
var _fast_slow_label: Label
var _speed_toast: Label
var _progress := 0.0
var _length_ms := 1.0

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
var _accuracy_sum := 0.0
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
var _judge_tween: Tween
@onready var _fx := Node2D.new()

var _support: Panel
var _timer: Label
var _votes: Array[Label] = []
var _effect: Label
var _boost := 0.0
var _shield := false
var _cheer := 0.0
var _last_second := 0.0
var _displayed_time := -1
var _displayed_votes := [-1, -1, -1]

var _paused := false
var _pause_layer: CanvasLayer
var _pause_list: ItemList

var _ended := false
var _result := ""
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
	if def.has("enemy"):
		enemy_name = Cast.name_of(def["enemy"])
		enemy_look = Cast.get_person(def["enemy"])
	else:
		enemy_name = def.get("name", "???")
		enemy_look = def.get("look", Cast.get_person("challenger"))
	enemy_attack = float(def.get("attack", 10))
	options = GameState.options_equipped.duplicate() if def.has("id") else []
	for o in def.get("forced_options", []):
		if not o in options:
			options.append(o)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# 입력 지연을 줄이기 위해 전투 중에는 수직 동기화를 끈다
	_saved_vsync = DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

	enemy_label.text = enemy_name
	_stage = load("res://assets/battle_bg/%s.png" % def.get("bg", "arena"))
	_sprite = A.sprite("battle_sprites", def.get("enemy", "challenger"))
	result_label.hide()
	result_label.add_theme_stylebox_override("normal", A.make_pixel_box(A.SURFACE, A.CRIMSON, 3))
	# 레인 위에 그리는 효과 (판정선 빛, VFX 히트 버스트, SUDDEN+ 커버, Hit Error Bar, RUSH 테두리)
	_fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fx.draw.connect(_draw_fx)
	add_child(_fx)
	judge_label.pivot_offset = judge_label.size / 2.0
	combo_label.add_theme_font_size_override("font_size", 64)
	combo_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))

	# DJMAX / EZ2ON 필수 플레이필드 설정 적용 (구버전 네이티브 바이너리와도 호환되도록 안전 체크)
	playfield.offset_ms = GameState.audio_offset_ms
	playfield.scroll_speed = GameState.scroll_speed
	playfield.volume = GameState.volume
	playfield.judge_y = 600.0 + GameState.judge_line_offset
	if "audio_output_mode" in playfield:
		playfield.set("audio_output_mode", GameState.audio_output_mode)
	if "dsp_buffer_size" in playfield:
		playfield.set("dsp_buffer_size", GameState.dsp_buffer_size)
	if "visual_offset_ms" in playfield:
		playfield.set("visual_offset_ms", GameState.visual_offset_ms)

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
	_length_ms = maxf(1.0, chart.get_last_note_ms())
	_key_count = chart.get_key_count()
	if _key_count == 4 and "custom_keys" in playfield:
		playfield.set("custom_keys", GameState.active_4k_keys())
	_lane_width = minf(playfield.field_width, 100.0 * _key_count)
	_lane_x = playfield.field_center_x - _lane_width / 2
	combo_label.position = Vector2(_lane_x, 170)
	combo_label.size = Vector2(_lane_width, 80)
	_apply_options(_key_count)
	_build_hud(chart)
	if not playfield.start(chart):
		_show_error("오디오(FMOD)를 시작하지 못했어요. 출력 창의 오류를 확인해 주세요.")
		return
	if playfield.get_failed_sound_count() > 0:
		push_warning("소리 파일 %d개를 읽지 못했습니다: %s" % [playfield.get_failed_sound_count(), path])
	enemy_max_hp = _perfect_damage(playfield.get_max_judgments()) * float(def.get("hp_ratio", 0.7))
	enemy_hp = enemy_max_hp
	player_hp = player_max_hp
	Audience.begin_battle(not def.get("forced_loss", false))
	Audience.stopped.connect(_stop_support)
	_post_fx = PluginBridge.setup_post_process(self, {
		"bloom": 0.16, "bloom_threshold": 0.84, "reactive_aberration": true, "reactive_glitch": true
	}, GameState.post_fx_mode)
	_update_stats()


func _apply_options(key_count: int) -> void:
	var names := []
	for o in options:
		names.append(Options.name_of(o))
		match o:
			"lenient": playfield.judge_scale = 1.25
			"tough": player_max_hp = 150.0
			"combo": _combo_mult = 1.5
			"fade": playfield.fade_in = 0.45
			"fast": playfield.scroll_speed = GameState.scroll_speed * 1.5
			"mirror":
				var m := PackedInt32Array()
				for i in key_count:
					m.append(key_count - 1 - i)
				playfield.lane_map = m
			"random":
				var lanes := range(key_count)
				lanes.shuffle()
				playfield.lane_map = PackedInt32Array(lanes)
	option_label.text = "   ".join(names)


func _build_hud(chart: RhythmChart) -> void:
	var track: Dictionary = def
	if not def.has("id") and def["chart_path"].begins_with("res://songs/story/"):
		track = Battles.TRACKS.data.get(def["chart_path"].get_file().get_basename(), {})
	var stamp := A.text($UI, track.get("tier", "FREE"), Rect2(676, 46, 154, 72), 27, A.BG_SHADOW, HORIZONTAL_ALIGNMENT_CENTER)
	stamp.add_theme_stylebox_override("normal", A.make_stamp(Color(track.get("color", "#b8adc8"))))
	var info := "%dK    %d BPM    SPD %.1f" % [_key_count, roundi(chart.get_bpm()), _display_speed()]
	if "random" in def.get("forced_options", []):
		info += "    RANDOM"
	elif track.get("style") == "overjoy":
		info += "    OVERDRIVE"
	A.text($UI, info, Rect2(854, 87, 370, 30), 18, A.INK_MUTED)
	_enemy_hp = A.text($UI, "", Rect2(1026, 439, 186, 38), 20, A.RED, HORIZONTAL_ALIGNMENT_RIGHT)
	_player_hp = A.text($UI, "", Rect2(1026, 532, 186, 38), 20, A.MINT, HORIZONTAL_ALIGNMENT_RIGHT)
	A.text($UI, "PLAYER", Rect2(676, 532, 314, 38), 22)
	A.text($UI, "ACC", Rect2(676, 614, 62, 46), 19, A.INK_MUTED)
	_accuracy = A.text($UI, "", Rect2(734, 614, 134, 46), 24, A.GOLD)
	_rank_badge = A.text($UI, "-", Rect2(870, 621, 46, 32), 18, A.BG_SHADOW, HORIZONTAL_ALIGNMENT_CENTER)
	_rank_badge.add_theme_stylebox_override("normal", A.make_stamp(A.GOLD))
	_miss = A.text($UI, "", Rect2(924, 614, 286, 46), 18, A.INK_MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	A.text($UI, "RUSH", Rect2(552, 40, 92, 44), 18, A.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_rush = A.text($UI, "", Rect2(552, 610, 92, 56), 28, A.GOLD, HORIZONTAL_ALIGNMENT_CENTER)

	_fast_slow_label = A.text($UI, "", Rect2(_lane_x, judge_label.position.y + 42, _lane_width, 26), 16, A.MINT, HORIZONTAL_ALIGNMENT_CENTER)
	_speed_toast = A.text($UI, "", Rect2(_lane_x, 112, _lane_width, 36), 22, A.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_speed_toast.add_theme_stylebox_override("normal", A.make_pixel_box(Color(0.08, 0.06, 0.14, 0.88), A.GOLD, 2))
	_speed_toast.hide()
	A.text($UI, "[1/2] 배속   [F5] 재시작   [ESC] 일시정지", Rect2(656, 676, 576, 20), 14, A.INK_MUTED, HORIZONTAL_ALIGNMENT_RIGHT)


func _display_speed() -> float:
	return GameState.scroll_speed / 0.9 * 5.0


func _adjust_live_speed(delta_step: int) -> void:
	GameState.scroll_speed = clampf(GameState.scroll_speed + delta_step * 0.09, 0.36, 2.7)
	var mult := 1.5 if "fast" in options else 1.0
	playfield.scroll_speed = GameState.scroll_speed * mult
	GameState.save_settings()
	_speed_toast.text = "SPEED  %.1f%s" % [_display_speed(), " (x1.5)" if mult > 1.0 else ""]
	_speed_toast.show()
	_speed_toast_timer = 1.15
	Game.play_sfx("cursor", -6.0)


func _update_stats() -> void:
	var acc := get_accuracy()
	_accuracy.text = "%.2f%%" % acc if _judged_count else "--.--%"
	_rank_badge.text = rank_of(acc) if _judged_count else "-"
	_miss.text = "MAX %d   MISS %d" % [max_combo, counts["MISS"]]
	_rush.text = "x%d" % rush_level
	_enemy_hp.text = "HP  %d%%" % ceili(maxf(0, enemy_hp) * 100 / maxf(1, enemy_max_hp))
	_player_hp.text = "HP  %d / %d" % [maxf(0, player_hp), player_max_hp]


func _build_support() -> void:
	_support = Panel.new()
	_support.position = Vector2(5, 86)
	_support.size = Vector2(94, 392)
	_support.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_support.add_theme_stylebox_override("panel", A.make_pixel_box())
	$UI.add_child(_support)
	var tag := A.text(_support, "리허설" if Audience.demo else "LIVE", Rect2(0, 0, 94, 38), 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	tag.add_theme_stylebox_override("normal", A.make_stamp(A.CRIMSON))
	if not Audience.voting:
		_support.size.y = 132
		A.text(_support, "다음 판\n부터 투표", Rect2(0, 46, 94, 72), 17, A.INK_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		return
	_timer = A.text(_support, "", Rect2(0, 42, 94, 44), 25, A.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	for i in 3:
		var y := 94 + 72 * i
		A.text(_support, Audience.COMMANDS[i], Rect2(0, y, 94, 26), 18, A.INK, HORIZONTAL_ALIGNMENT_CENTER)
		_votes.append(A.text(_support, "", Rect2(0, y + 26, 94, 36), 22, A.MINT, HORIZONTAL_ALIGNMENT_CENTER))
	_effect = A.text(_support, "", Rect2(0, 312, 94, 74), 16, A.GOLD, HORIZONTAL_ALIGNMENT_CENTER)


func _stop_support() -> void:
	_boost = 0.0
	_shield = false
	_cheer = 0.0
	if _support:
		_support.queue_free()
		_support = null
		_votes.clear()
		_displayed_time = -1
		_displayed_votes.fill(-1)


func _tick_support(seconds: float) -> void:
	if not _support:
		_build_support()
	if not Audience.voting:
		return
	_boost = maxf(0.0, _boost - seconds)
	_cheer = maxf(0.0, _cheer - seconds)
	var support := Audience.advance(seconds)
	if not support.is_empty():
		_displayed_time = -1
	match support:
		"!공격":
			_boost = 10.0
		"!방어":
			_shield = true
		"!러시":
			if rush_level < RUSH_MAX:
				rush_level += 1
				_best_rush = maxi(_best_rush, rush_level)
				Game.play_sfx("rush_up", -3.0)
			_rush_flash = 0.6
			_cheer = 3.0
			_update_stats()
	for i in 3:
		if _displayed_votes[i] != Audience.counts[i]:
			_displayed_votes[i] = Audience.counts[i]
			_votes[i].text = str(Audience.counts[i])
	var remaining := ceili(Audience.time_left)
	if remaining == _displayed_time:
		return
	_displayed_time = remaining
	_timer.text = "%d초" % remaining
	var lines := PackedStringArray()
	if _boost > 0.0:
		lines.append("공격 %d초" % ceili(_boost))
	elif _cheer > 0.0:
		lines.append("러시 ×%d" % rush_level)
	if _shield:
		lines.append("방어 1회")
	_effect.text = "!응원" if lines.is_empty() else "\n".join(lines)


func _exit_tree() -> void:
	_close_pause()
	if not _ended:
		Audience.end_battle()
	DisplayServer.window_set_vsync_mode(_saved_vsync)


func _process(delta: float) -> void:
	if _paused:
		return
	if not _ended:
		var song_ms := playfield.get_song_time_ms()
		_progress = clampf(song_ms / _length_ms, 0, 1)
		var second := maxf(0.0, song_ms / 1000.0)
		if Audience.active:
			_tick_support(second - _last_second)
		_last_second = second
	for lane in _flash.keys():
		_flash[lane][0] -= delta
		if _flash[lane][0] <= 0.0:
			_flash.erase(lane)
	if _speed_toast_timer > 0.0:
		_speed_toast_timer = maxf(0.0, _speed_toast_timer - delta)
		if _speed_toast_timer <= 0.0:
			_speed_toast.hide()
	var kept_errors := []
	for e in _hit_errors:
		e[1] += delta
		if e[1] < 2.2:
			kept_errors.append(e)
	_hit_errors = kept_errors
	_rush_flash = maxf(0.0, _rush_flash - delta)
	if _miss_fx_timer > 0.0:
		_miss_fx_timer = maxf(0.0, _miss_fx_timer - delta)
		PluginBridge.set_fx(_post_fx, "aberration", 0.45 * _miss_fx_timer / 0.18)
	queue_redraw()
	_fx.queue_redraw()


func _open_pause() -> void:
	if _paused or _ended:
		return
	_paused = true
	playfield.set_process(false)
	playfield.set_process_input(false)
	_pause_layer = CanvasLayer.new()
	add_child(_pause_layer)
	Ui.push_layer(_pause_layer, 30)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.06, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_layer.add_child(dim)
	var v := Ui.make_panel(_pause_layer, Rect2(440, 210, 400, 300), "일시정지")
	_pause_list = Ui.item_list(["계속하기", "처음부터 다시  [F5]", "포기하고 나가기"])
	v.add_child(_pause_list)
	v.add_child(Ui.label("[↑↓] 선택  [Z] 확인  [ESC] 계속", 15, A.INK_MUTED))
	_pause_list.grab_focus()
	Game.play_sfx("cursor", -4.0)


func _close_pause() -> void:
	if not _paused:
		return
	_paused = false
	if is_instance_valid(_pause_layer):
		_pause_layer.queue_free()
	_pause_layer = null
	_pause_list = null
	if is_instance_valid(playfield):
		playfield.set_process(true)
		playfield.set_process_input(true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if _paused:
		if event.is_action_pressed("cancel") or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE):
			get_viewport().set_input_as_handled()
			Game.play_sfx("cancel", -3.0)
			_close_pause()
		elif event.is_action_pressed("interact"):
			get_viewport().set_input_as_handled()
			var idx: int = _pause_list.get_selected_items()[0] if _pause_list and not _pause_list.get_selected_items().is_empty() else 0
			Game.play_sfx("confirm", -3.0)
			_close_pause()
			if idx == 1:
				_ended = true
				playfield.stop()
				finished.emit("retry")
			elif idx == 2:
				_ended = true
				playfield.stop()
				finished.emit("lose")
		return

	if _result != "" and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		finished.emit(_result)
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
				_ended = true
				playfield.stop()
				finished.emit("retry")
			KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				_open_pause()


## 모두 100%로 쳤을 때의 피해 합 (RUSH 포함). 적 HP는 이 값 x hp_ratio
func _perfect_damage(judgments: int) -> float:
	var total := 0.0
	var level := 1
	var gauge := 0.0
	for c in range(1, judgments + 1):
		total += _hit_damage(1.0, c, level)
		gauge += RUSH_GAIN
		if gauge >= 100.0:
			gauge = 0.0
			level = mini(level + 1, RUSH_MAX)
	return total


func _hit_damage(rate: float, p_combo: int, level: int) -> float:
	return BASE_DAMAGE * rate * (1.0 + minf(p_combo, 100) * 0.01 * _combo_mult) * (1.0 + (level - 1) * RUSH_BONUS)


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
		has_err = not is_nan(err_ms) # 롱노트 끝 판정에는 오차가 없다
	if has_err:
		_hit_errors.append([err_ms, 0.0])
		if _hit_errors.size() > 28:
			_hit_errors.pop_front()
		if absf(err_ms) > 20.0:
			if err_ms < 0.0:
				fast_count += 1
			else:
				slow_count += 1

	var vfx_key := "hit_miss"
	if accuracy > 0.0:
		vfx_key = "hit_perfect" if judge == "PERFECT" else "hit_great"
		if GameState.keysound_volume > 0.01:
			Game.play_sfx("hit_perfect" if judge == "PERFECT" else "hit_great", ks_db)
		combo += 1
		max_combo = maxi(max_combo, combo)
		enemy_hp -= _hit_damage(accuracy, combo, rush_level) * (1.15 if _boost > 0.0 else 1.0)
		if accuracy >= 1.0:
			_full_rate_count += 1
		if judge == "PERFECT" and "heal" in options:
			player_hp = minf(player_max_hp, player_hp + 1.0)
		rush_gauge += accuracy * RUSH_GAIN
		if rush_gauge >= 100.0:
			rush_gauge = 0.0
			if rush_level < RUSH_MAX:
				rush_level += 1
				_best_rush = maxi(_best_rush, rush_level)
				_rush_flash = 0.6
				Game.play_sfx("rush_up", -3.0)
	else:
		Game.play_sfx("hit_miss", -4.0)
		combo = 0
		rush_level = 1
		rush_gauge = 0.0
		_displayed_time = -1
		if _shield:
			_shield = false
			Game.play_sfx("puzzle_ok", -4.0)
		else:
			player_hp -= enemy_attack
			if "onelife" in options:
				player_hp = 0.0
			_miss_fx_timer = 0.18
	_update_stats()
	_show_judge(accuracy, err_ms, has_err)
	_flash[lane] = [0.18, _rate_color(accuracy), vfx_key]
	combo_label.text = "%d" % combo if combo >= 2 else ""
	PluginBridge.set_fx(_post_fx, "bloom", clampf(0.16 + float(rush_level - 1) * 0.08 + minf(0.10, float(combo) * 0.0008), 0.14, 0.42))

	if enemy_hp <= 0.0:
		_finish("win")
	elif player_hp <= 0.0:
		_finish("lose")


func _show_judge(rate: float, err_ms := 0.0, has_err := false) -> void:
	judge_label.text = "MISS" if rate <= 0.0 else "%d%%" % roundi(rate * 100.0)
	judge_label.add_theme_color_override("font_color", _rate_color(rate))
	if GameState.show_fast_slow and has_err and rate > 0.0 and absf(err_ms) > 20.0:
		var is_fast := err_ms < 0.0
		_fast_slow_label.text = "FAST  %+dms" % roundi(err_ms) if is_fast else "SLOW  %+dms" % roundi(err_ms)
		_fast_slow_label.add_theme_color_override("font_color", Color(0.45, 0.85, 1.0) if is_fast else Color(1.0, 0.45, 0.5))
		_fast_slow_label.modulate.a = 1.0
	else:
		_fast_slow_label.text = ""
	if _judge_tween:
		_judge_tween.kill()
	judge_label.scale = Vector2(1.35, 1.35)
	judge_label.modulate.a = 1.0
	_judge_tween = create_tween()
	_judge_tween.tween_property(judge_label, "scale", Vector2.ONE, 0.08)
	_judge_tween.tween_interval(0.35)
	_judge_tween.tween_property(judge_label, "modulate:a", 0.0, 0.2)
	_judge_tween.parallel().tween_property(_fast_slow_label, "modulate:a", 0.0, 0.2)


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
	if not _ended:
		_finish("win" if enemy_hp <= 0.0 else "lose")


func get_accuracy() -> float:
	return _accuracy_sum / maxi(_judged_count, 1) * 100.0


func _finish(result: String) -> void:
	_ended = true
	_close_pause()
	_stop_support()
	Audience.end_battle()
	enemy_hp = maxf(enemy_hp, 0.0)
	player_hp = maxf(player_hp, 0.0)
	playfield.stop()
	Game.play_sfx("battle_win" if result == "win" else "battle_lose", -2.0)
	judge_label.hide()
	_fast_slow_label.hide()
	combo_label.hide()
	var reward := ""
	if result == "win":
		var pts := Game.record_win(def, get_accuracy())
		if pts > 0:
			reward = "\n%d P 획득" % pts
	var badge := ""
	# 적 HP가 먼저 0이 되면 곡이 중간에 끝나므로, 그때까지 MISS가 없으면 풀콤보로 친다
	if counts["MISS"] == 0 and _judged_count > 0:
		badge = "\nPERFECT PLAY" if _full_rate_count == _judged_count else "\nFULL COMBO"
	var fs_line := "\nFAST %d   SLOW %d" % [fast_count, slow_count] if (fast_count + slow_count) > 0 else ""
	result_label.text = "%s\n\n%s   정확도 %.2f%%%s\n최대 콤보 %d   최고 RUSH x%d\nPERFECT %d  GREAT %d  GOOD %d  MISS %d%s%s\n\n[Z] 계속" % [
		"클리어!" if result == "win" else "폭사...", rank_of(get_accuracy()), get_accuracy(), badge, max_combo, _best_rush,
		counts["PERFECT"], counts["GREAT"], counts["GOOD"], counts["MISS"], fs_line, reward]
	result_label.show()
	# 마지막으로 누른 키가 바로 결과창을 넘기지 않도록 잠깐 기다린다.
	await get_tree().create_timer(0.5).timeout
	_result = result


func _show_error(message: String) -> void:
	_ended = true
	judge_label.hide()
	combo_label.hide()
	result_label.text = "채보를 불러오지 못했어요.\n\n%s\n\n[Z] 돌아가기" % message
	result_label.show()
	_result = "lose"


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
	var bob := roundf(sin(Time.get_ticks_msec() / 260.0) * 3.0)
	if _sprite:
		draw_texture_rect(_sprite, Rect2(816, 165 - bob, 256, 256), false)
	else:
		Cast.draw_person(self, enemy_look, Vector2i.DOWN, 3.4, bob, Vector2(944, 318))
	_draw_bar(Vector2(676, 480), 536, enemy_hp / maxf(enemy_max_hp, 1.0), A.RED)
	_draw_bar(Vector2(676, 574), 536, player_hp / player_max_hp, A.MINT)
	draw_rect(Rect2(676, 608, 536, 2), A.BORDER)
	var rush_color := A.RED.lerp(A.GOLD, (rush_level - 1) / float(RUSH_MAX - 1))
	for i in 50:
		var filled := rush_level == RUSH_MAX or i * 2 < rush_gauge
		draw_rect(Rect2(588, 592 - i * 10, 20, 8), rush_color if filled else A.BORDER)


func _draw_fx() -> void:
	var w := _lane_width / maxi(_key_count, 1)
	# SUDDEN+ 레인 커버 (상단 셔터)
	if GameState.lane_cover > 0.01:
		var cover_h := playfield.judge_y * GameState.lane_cover
		_fx.draw_rect(Rect2(_lane_x, 0, _lane_width, cover_h), Color(0.06, 0.04, 0.10, 0.96))
		_fx.draw_rect(Rect2(_lane_x, cover_h - 4, _lane_width, 4), A.CRIMSON)

	# 판정선 히트 플래시 + 픽셀아트 VFX 히트 버스트
	for lane in _flash:
		var t: float = clampf(float(_flash[lane][0]) / 0.18, 0.0, 1.0)
		var c: Color = _flash[lane][1]
		var vfx_key: String = _flash[lane][2]
		var cx := _lane_x + (float(lane) + 0.5) * w
		_fx.draw_rect(Rect2(_lane_x + lane * w, playfield.judge_y - 38, w, 76), Color(c, 0.36 * t))
		var vtex := A.sprite("vfx", vfx_key)
		if vtex != null:
			var sz := lerpf(84.0, 56.0, t)
			_fx.draw_texture_rect(vtex, Rect2(cx - sz * 0.5, playfield.judge_y - sz * 0.5, sz, sz), false, Color(1, 1, 1, t))

	# 실시간 판정 오차 바 (Hit Error Bar: 좌=FAST 청록, 중앙=PERFECT 금색, 우=SLOW 진홍)
	if GameState.show_hit_error and not _ended:
		var bar_w := _lane_width * 0.72
		var bar_x := _lane_x + (_lane_width - bar_w) * 0.5
		var bar_y := playfield.judge_y + 20.0
		_fx.draw_rect(Rect2(bar_x, bar_y, bar_w, 6), Color(0.08, 0.06, 0.14, 0.85))
		_fx.draw_rect(Rect2(bar_x + bar_w * 0.5 - 1, bar_y - 3, 2, 12), A.GOLD)
		for e in _hit_errors:
			var err: float = clampf(float(e[0]) / 120.0, -1.0, 1.0)
			var alpha: float = clampf(1.0 - float(e[1]) / 2.2, 0.0, 1.0)
			var mx := bar_x + bar_w * (0.5 + err * 0.5)
			var col := A.GOLD if absf(float(e[0])) <= 20.0 else (Color(0.45, 0.85, 1.0) if float(e[0]) < 0.0 else A.RED)
			_fx.draw_rect(Rect2(mx - 1.5, bar_y - 2, 3, 10), Color(col, alpha * 0.9))

	if rush_level >= 2:
		var color := A.RED.lerp(A.GOLD, (rush_level - 2) / float(RUSH_MAX - 2))
		for x in [_lane_x - 6, _lane_x + _lane_width]:
			_fx.draw_rect(Rect2(x, 0, 6, 720), color.lightened(_rush_flash))


func _draw_bar(pos: Vector2, width: float, ratio: float, color: Color) -> void:
	draw_rect(Rect2(pos, Vector2(width, 18)), A.BG_SHADOW)
	draw_rect(Rect2(pos, Vector2(roundf(width * clampf(ratio, 0, 1)), 18)), color)
	for i in range(1, 20):
		draw_rect(Rect2(pos + Vector2(roundf(width * i / 20), 0), Vector2(2, 18)), A.SURFACE)
