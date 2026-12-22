extends Node2D
## 리듬 전투의 게임 규칙(HP, 룰렛 옵션, 결과창).
## 채보 재생, 입력, 판정, 노트 그리기는 C++ RhythmPlayfield가 한다.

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
var _miss: Label
var _enemy_hp: Label
var _player_hp: Label
var _rush: Label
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
var _accuracy_sum := 0.0
var _judged_count := 0
var _combo_mult := 1.0
var rush_level := 1
var rush_gauge := 0.0
var _best_rush := 1
var _full_rate_count := 0
var _key_count := 4
var _flash := {} # 레인 -> [남은 시간, 색]
var _rush_flash := 0.0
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
	# 입력 지연을 줄이기 위해 전투 중에는 수직 동기화를 끈다
	_saved_vsync = DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

	enemy_label.text = enemy_name
	_stage = load("res://assets/battle_bg/%s.png" % def.get("bg", "arena"))
	_sprite = A.sprite("battle_sprites", def.get("enemy", "challenger"))
	result_label.hide()
	result_label.add_theme_stylebox_override("normal", A.make_pixel_box(A.SURFACE, A.CRIMSON, 3))
	# 레인 위에 그리는 효과 (판정선 빛, RUSH 테두리)
	_fx.draw.connect(_draw_fx)
	add_child(_fx)
	judge_label.pivot_offset = judge_label.size / 2.0
	combo_label.add_theme_font_size_override("font_size", 64)
	combo_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	playfield.offset_ms = GameState.audio_offset_ms
	playfield.scroll_speed = GameState.scroll_speed
	playfield.volume = GameState.volume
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
	_lane_width = minf(playfield.field_width, 100.0 * _key_count)
	_lane_x = playfield.field_center_x - _lane_width / 2
	combo_label.position = Vector2(_lane_x, 170)
	combo_label.size = Vector2(_lane_width, 80)
	_apply_options(_key_count)
	_build_hud(chart)
	if not playfield.start(chart):
		_show_error("오디오(FMOD)를 시작할 수 없습니다. 출력 창의 오류를 확인하세요.")
		return
	if playfield.get_failed_sound_count() > 0:
		push_warning("소리 파일 %d개를 읽지 못했습니다: %s" % [playfield.get_failed_sound_count(), path])
	enemy_max_hp = _perfect_damage(playfield.get_max_judgments()) * float(def.get("hp_ratio", 0.7))
	enemy_hp = enemy_max_hp
	player_hp = player_max_hp
	Audience.begin_battle(not def.get("forced_loss", false))
	Audience.stopped.connect(_stop_support)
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
	option_label.text = "  /  ".join(names) if not names.is_empty() else "기본 설정"


func _build_hud(chart: RhythmChart) -> void:
	var track: Dictionary = def
	if not def.has("id") and def["chart_path"].begins_with("res://songs/story/"):
		track = Battles.TRACKS.data.get(def["chart_path"].get_file().get_basename(), {})
	var stamp := A.text($UI, track.get("tier", "FREE"), Rect2(676, 46, 154, 72), 27, A.BG_SHADOW, HORIZONTAL_ALIGNMENT_CENTER)
	stamp.add_theme_stylebox_override("normal", A.make_stamp(Color(track.get("color", "#b8adc8"))))
	var info := "%dK    %d BPM" % [_key_count, roundi(chart.get_bpm())]
	if "random" in def.get("forced_options", []):
		info += "    RANDOM"
	elif track.get("style") == "overjoy":
		info += "    OVERJOY"
	A.text($UI, info, Rect2(854, 87, 355, 30), 19, A.INK_MUTED)
	_enemy_hp = A.text($UI, "", Rect2(1026, 439, 186, 38), 20, A.RED, HORIZONTAL_ALIGNMENT_RIGHT)
	_player_hp = A.text($UI, "", Rect2(1026, 532, 186, 38), 20, A.MINT, HORIZONTAL_ALIGNMENT_RIGHT)
	A.text($UI, "PLAYER", Rect2(676, 532, 314, 38), 22)
	A.text($UI, "ACC", Rect2(676, 614, 72, 46), 19, A.INK_MUTED)
	_accuracy = A.text($UI, "", Rect2(744, 614, 152, 46), 25, A.GOLD)
	_miss = A.text($UI, "", Rect2(920, 614, 282, 46), 19, A.INK_MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	A.text($UI, "RUSH", Rect2(552, 40, 92, 44), 18, A.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_rush = A.text($UI, "", Rect2(552, 610, 92, 56), 28, A.GOLD, HORIZONTAL_ALIGNMENT_CENTER)


func _update_stats() -> void:
	_accuracy.text = "%.2f%%" % get_accuracy() if _judged_count else "--.--%"
	_miss.text = "MAX %d     MISS %d" % [max_combo, counts["MISS"]]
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
			rush_level = mini(rush_level + 1, RUSH_MAX)
			_best_rush = maxi(_best_rush, rush_level)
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
	if not _ended:
		Audience.end_battle()
	DisplayServer.window_set_vsync_mode(_saved_vsync)


func _process(delta: float) -> void:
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
	_rush_flash = maxf(0.0, _rush_flash - delta)
	queue_redraw()
	_fx.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _result != "" and event.is_action_pressed("interact"):
		finished.emit(_result)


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
	if accuracy > 0.0:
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
	else:
		combo = 0
		rush_level = 1
		rush_gauge = 0.0
		_displayed_time = -1
		if _shield:
			_shield = false
		else:
			player_hp -= enemy_attack
		if "onelife" in options:
			player_hp = 0.0
	_update_stats()
	_show_judge(accuracy)
	_flash[lane] = [0.15, _rate_color(accuracy)]
	combo_label.text = "%d" % combo if combo >= 2 else ""

	if enemy_hp <= 0.0:
		_finish("win")
	elif player_hp <= 0.0:
		_finish("lose")


func _show_judge(rate: float) -> void:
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
	if not _ended:
		_finish("win" if enemy_hp <= 0.0 else "lose")


func get_accuracy() -> float:
	return _accuracy_sum / maxi(_judged_count, 1) * 100.0


func _finish(result: String) -> void:
	_ended = true
	_stop_support()
	Audience.end_battle()
	enemy_hp = maxf(enemy_hp, 0.0)
	player_hp = maxf(player_hp, 0.0)
	playfield.stop()
	judge_label.hide()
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
	result_label.text = "%s\n\n%s   정확도 %.2f%%%s\n최대 콤보 %d   최고 RUSH x%d\nPERFECT %d  GREAT %d  GOOD %d  MISS %d%s\n\n[Z] 계속" % [
		"클리어!" if result == "win" else "폭사...", rank_of(get_accuracy()), get_accuracy(), badge, max_combo, _best_rush,
		counts["PERFECT"], counts["GREAT"], counts["GOOD"], counts["MISS"], reward]
	result_label.show()
	# 마지막으로 누른 키가 바로 결과창을 넘기지 않도록 잠깐 기다린다.
	await get_tree().create_timer(0.5).timeout
	_result = result


func _show_error(message: String) -> void:
	_ended = true
	judge_label.hide()
	combo_label.hide()
	result_label.text = "채보를 불러오지 못했습니다\n\n%s\n\n[Z] 돌아가기" % message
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
	for lane in _flash:
		var t: float = _flash[lane][0] / 0.15
		var c: Color = _flash[lane][1]
		_fx.draw_rect(Rect2(_lane_x + lane * w, playfield.judge_y - 40, w, 80), Color(c, 0.45 * t))
	if rush_level >= 2:
		var color := A.RED.lerp(A.GOLD, (rush_level - 2) / float(RUSH_MAX - 2))
		for x in [_lane_x - 6, _lane_x + _lane_width]:
			_fx.draw_rect(Rect2(x, 0, 6, 720), color.lightened(_rush_flash))


func _draw_bar(pos: Vector2, width: float, ratio: float, color: Color) -> void:
	draw_rect(Rect2(pos, Vector2(width, 18)), A.BG_SHADOW)
	draw_rect(Rect2(pos, Vector2(roundf(width * clampf(ratio, 0, 1)), 18)), color)
	for i in range(1, 20):
		draw_rect(Rect2(pos + Vector2(roundf(width * i / 20), 0), Vector2(2, 18)), A.SURFACE)
