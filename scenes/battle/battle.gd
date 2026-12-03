extends Node2D
## 리듬 전투의 게임 규칙(HP, 룰렛 옵션, 결과창).
## 채보 재생, 입력, 판정, 노트 그리기는 C++ RhythmPlayfield가 한다.

signal finished(result: String)

const BASE_DAMAGE := 10.0
const PLAYER_MAX_HP := 100.0
## RUSH: 맞힐 때마다 게이지가 정확도 x RUSH_GAIN만큼 차고, 가득 차면 단계가 오른다 (최대 x5).
## 단계마다 피해 +15%. MISS가 나면 x1, 게이지 0으로 돌아간다.
const RUSH_GAIN := 4.0
const RUSH_MAX := 5
const RUSH_BONUS := 0.15
const LANE_X0 := 120.0
const LANE_WIDTH := 440.0
const JUDGE_Y := 600.0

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
var _fx := Node2D.new()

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
	result_label.hide()
	# 레인 위에 그리는 효과 (판정선 빛, RUSH 테두리)
	_fx.draw.connect(_draw_fx)
	add_child(_fx)
	judge_label.pivot_offset = judge_label.size / 2.0
	combo_label.add_theme_font_size_override("font_size", 64)
	combo_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	combo_label.position = Vector2(LANE_X0, 170)
	combo_label.size = Vector2(LANE_WIDTH, 80)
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
	song_label.text = "♪ %s" % def.get("song", chart.get_title())
	_key_count = chart.get_key_count()
	_apply_options(_key_count)
	if not playfield.start(chart):
		_show_error("오디오(FMOD)를 시작할 수 없습니다. 출력 창의 오류를 확인하세요.")
		return
	if playfield.get_failed_sound_count() > 0:
		push_warning("소리 파일 %d개를 읽지 못했습니다: %s" % [playfield.get_failed_sound_count(), path])
	enemy_max_hp = _perfect_damage(playfield.get_max_judgments()) * float(def.get("hp_ratio", 0.7))
	enemy_hp = enemy_max_hp
	player_hp = player_max_hp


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
	option_label.text = "옵션: " + (", ".join(names) if not names.is_empty() else "없음")


func _exit_tree() -> void:
	DisplayServer.window_set_vsync_mode(_saved_vsync)


func _process(delta: float) -> void:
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
		enemy_hp -= _hit_damage(accuracy, combo, rush_level)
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
		player_hp -= enemy_attack
		if "onelife" in options:
			player_hp = 0.0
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
		"승리!" if result == "win" else "패배...", rank_of(get_accuracy()), get_accuracy(), badge, max_combo, _best_rush,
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
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.06, 0.02, 0.05))
	# 오른쪽 패널: 적과 HP
	draw_rect(Rect2(760, 120, 360, 300), Color(0.12, 0.05, 0.09))
	Cast.draw_person(self, enemy_look, Vector2i.DOWN, 4.0, sin(Time.get_ticks_msec() / 300.0) * 2.0, Vector2(940, 300))
	_draw_bar(Vector2(760, 440), 360, enemy_hp / maxf(enemy_max_hp, 1.0), Color(0.9, 0.2, 0.3))
	draw_rect(Rect2(760, 560, 360, 4), Color(0.4, 0.3, 0.35))
	_draw_bar(Vector2(760, 620), 360, player_hp / player_max_hp, Color(0.3, 0.8, 0.5))
	# RUSH 게이지 (레인 오른쪽 세로 막대)
	var gx := LANE_X0 + LANE_WIDTH + 24.0
	var rush_color := Color(1.0, 0.3, 0.4).lerp(Color(1.0, 0.85, 0.3), (rush_level - 1) / float(RUSH_MAX - 1))
	draw_rect(Rect2(gx, 100, 18, 500), Color(0.15, 0.1, 0.12))
	var gh := 500.0 * (1.0 if rush_level >= RUSH_MAX else rush_gauge / 100.0)
	draw_rect(Rect2(gx, 600 - gh, 18, gh), rush_color)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(gx - 20, 90), "RUSH", HORIZONTAL_ALIGNMENT_CENTER, 58, 16, Color(1, 1, 1, 0.7))
	draw_string(font, Vector2(gx - 20, 640), "x%d" % rush_level, HORIZONTAL_ALIGNMENT_CENTER, 58, 24 + int(_rush_flash * 20), rush_color)


func _draw_fx() -> void:
	var w := LANE_WIDTH / maxi(_key_count, 1)
	for lane in _flash:
		var t: float = _flash[lane][0] / 0.15
		var c: Color = _flash[lane][1]
		_fx.draw_rect(Rect2(LANE_X0 + lane * w, JUDGE_Y - 40, w, 80), Color(c, 0.45 * t))
	# RUSH x2 이상이면 레인 테두리가 맥박처럼 빛난다
	if rush_level >= 2:
		var pulse := 0.35 + 0.25 * sin(Time.get_ticks_msec() / 120.0) + _rush_flash
		var c := Color(1.0, 0.3, 0.4).lerp(Color(1.0, 0.85, 0.3), (rush_level - 2) / float(RUSH_MAX - 2))
		var width := 2.0 + rush_level
		_fx.draw_rect(Rect2(LANE_X0 - width, 0, width, 720), Color(c, pulse))
		_fx.draw_rect(Rect2(LANE_X0 + LANE_WIDTH, 0, width, 720), Color(c, pulse))


func _draw_bar(pos: Vector2, width: float, ratio: float, color: Color) -> void:
	draw_rect(Rect2(pos, Vector2(width, 22)), Color(0.15, 0.1, 0.12))
	draw_rect(Rect2(pos, Vector2(width * clampf(ratio, 0.0, 1.0), 22)), color)
