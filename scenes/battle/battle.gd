extends Node2D
## 4키 리듬 전투.
## 정확히 칠수록 적 HP가 깎이고, MISS가 나면 플레이어 HP가 깎인다.

signal finished(result: String)

const LANE_ACTIONS := ["lane_0", "lane_1", "lane_2", "lane_3"]
const LANE_KEYS := ["D", "F", "J", "K"]
const LANE_X := 140.0
const LANE_W := 100.0
const JUDGE_Y := 600.0
const SCROLL := 0.9  # 1ms당 픽셀 (= 초당 900px)
const LEAD_IN_MS := 2000.0  # 곡 시작 전 대기 시간

## [판정 범위(ms), 이름, 정확도]
const WINDOWS := [
	[40.0, "PERFECT", 1.0],
	[80.0, "GREAT", 0.8],
	[120.0, "GOOD", 0.5],
]
const MISS_MS := 120.0
const BASE_DAMAGE := 10.0
const PLAYER_MAX_HP := 100.0

var enemy_name := ""
var enemy_color := Color.INDIAN_RED
var enemy_max_hp := 100.0
var enemy_hp := 100.0
var enemy_attack := 10.0
var player_hp := PLAYER_MAX_HP

var chart: Chart
var notes: Array[Dictionary] = []  # 채보 노트 + 진행 상태(judged, holding)
var combo := 0
var max_combo := 0
var counts := {"PERFECT": 0, "GREAT": 0, "GOOD": 0, "MISS": 0}
var _accuracy_sum := 0.0
var _judged_count := 0
var _held := [false, false, false, false]
var _last_judge := ""
var _judge_flash := 0.0

var _chart_path := ""
var _start_usec := 0
var _music_started := false
var _ended := false
var _result := ""

@onready var music: AudioStreamPlayer = $Music
@onready var judge_label: Label = $UI/Judge
@onready var combo_label: Label = $UI/Combo
@onready var enemy_label: Label = $UI/EnemyName
@onready var result_label: Label = $UI/Result


func setup(enemy: Dictionary) -> void:
	enemy_name = enemy.get("name", "???")
	enemy_color = enemy.get("color", Color.INDIAN_RED)
	enemy_max_hp = float(enemy.get("max_hp", 100))
	enemy_attack = float(enemy.get("attack", 10))
	_chart_path = enemy["chart_path"]


func _ready() -> void:
	enemy_hp = enemy_max_hp
	enemy_label.text = enemy_name
	result_label.hide()
	_make_key_labels()

	chart = Chart.load_file(_chart_path)
	for n in chart.notes:
		var note := n.duplicate()
		note["judged"] = false
		note["holding"] = false
		notes.append(note)
	if chart.audio != "":
		music.stream = load(chart.audio)
	else:
		var last: Dictionary = chart.notes[-1]
		music.stream = chart.build_metronome(last["t_ms"] + last["len_ms"] + 2000.0)
	music.finished.connect(_on_music_finished)
	_start_usec = Time.get_ticks_usec()


## 현재 곡 위치(ms). 곡 시작 전에는 음수.
func song_time_ms() -> float:
	if not _music_started:
		var elapsed := (Time.get_ticks_usec() - _start_usec) / 1000.0
		return elapsed - LEAD_IN_MS - GameState.audio_offset_ms
	var t := music.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
	return t * 1000.0 - GameState.audio_offset_ms


func _process(delta: float) -> void:
	_judge_flash = maxf(0.0, _judge_flash - delta * 3.0)
	queue_redraw()
	if _ended:
		return
	var t := song_time_ms()
	if not _music_started and t >= -GameState.audio_offset_ms:
		music.play()
		_music_started = true

	for note in notes:
		if note["judged"]:
			if note["holding"] and t >= note["t_ms"] + note["len_ms"]:
				note["holding"] = false
				_apply("PERFECT", 1.0)  # 롱노트 끝까지 유지
			continue
		if t - note["t_ms"] > MISS_MS:
			note["judged"] = true
			_apply("MISS", 0.0)
		elif note["t_ms"] - t > MISS_MS:
			break  # 정렬되어 있으므로 뒤 노트는 아직 멀다


func _unhandled_input(event: InputEvent) -> void:
	if _ended:
		if _result != "" and event.is_action_pressed("interact"):
			finished.emit(_result)
		return
	for lane in 4:
		if event.is_action_pressed(LANE_ACTIONS[lane]) and not event.is_echo():
			_held[lane] = true
			_on_press(lane)
		elif event.is_action_released(LANE_ACTIONS[lane]):
			_held[lane] = false
			_on_release(lane)


func _on_press(lane: int) -> void:
	var t := song_time_ms()
	for note in notes:
		if note["judged"] or note["lane"] != lane:
			continue
		var diff: float = absf(t - note["t_ms"])
		if diff > MISS_MS:
			return  # 가장 가까운 노트가 판정 범위 밖 (너무 일찍 누름)
		note["judged"] = true
		for w in WINDOWS:
			if diff <= w[0]:
				_apply(w[1], w[2])
				break
		if note["len_ms"] > 0.0:
			note["holding"] = true
		return


func _on_release(lane: int) -> void:
	var t := song_time_ms()
	for note in notes:
		if note["holding"] and note["lane"] == lane:
			note["holding"] = false
			if t < note["t_ms"] + note["len_ms"] - MISS_MS:
				_apply("MISS", 0.0)  # 롱노트를 일찍 뗌
			else:
				_apply("PERFECT", 1.0)
			return


func _apply(judge: String, accuracy: float) -> void:
	counts[judge] += 1
	_judged_count += 1
	_accuracy_sum += accuracy
	_last_judge = judge
	_judge_flash = 1.0
	if accuracy > 0.0:
		combo += 1
		max_combo = maxi(max_combo, combo)
		enemy_hp -= BASE_DAMAGE * accuracy * (1.0 + minf(combo, 100) * 0.01)
	else:
		combo = 0
		player_hp -= enemy_attack
	judge_label.text = judge
	combo_label.text = "%d COMBO" % combo if combo >= 2 else ""

	if enemy_hp <= 0.0:
		_finish("win")
	elif player_hp <= 0.0:
		_finish("lose")


func _on_music_finished() -> void:
	if not _ended:
		_finish("win" if enemy_hp <= 0.0 else "lose")


func _finish(result: String) -> void:
	_ended = true
	enemy_hp = maxf(enemy_hp, 0.0)
	player_hp = maxf(player_hp, 0.0)
	music.stop()
	judge_label.hide()
	combo_label.hide()
	var acc := get_accuracy()
	result_label.text = "%s\n\n정확도 %.2f%%   최대 콤보 %d\nPERFECT %d  GREAT %d  GOOD %d  MISS %d\n\n[Z] 계속" % [
		"승리!" if result == "win" else "패배...", acc, max_combo,
		counts["PERFECT"], counts["GREAT"], counts["GOOD"], counts["MISS"]]
	result_label.show()
	# 마지막으로 누른 키가 바로 결과창을 넘기지 않도록 잠깐 기다린다.
	await get_tree().create_timer(0.5).timeout
	_result = result


func get_accuracy() -> float:
	return _accuracy_sum / maxi(_judged_count, 1) * 100.0


func _make_key_labels() -> void:
	for lane in 4:
		var label := Label.new()
		label.text = LANE_KEYS[lane]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.position = Vector2(LANE_X + lane * LANE_W, JUDGE_Y + 40)
		label.size = Vector2(LANE_W, 30)
		$UI.add_child(label)


func _lane_color(lane: int) -> Color:
	return Color(0.9, 0.15, 0.25) if lane == 0 or lane == 3 else Color(0.95, 0.95, 0.95)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.06, 0.02, 0.05))
	# 레인
	for lane in 4:
		var x := LANE_X + lane * LANE_W
		var bg := Color(0.12, 0.08, 0.1)
		if _held[lane]:
			bg = Color(0.3, 0.12, 0.18)
		draw_rect(Rect2(x, 0, LANE_W, 720), bg)
		draw_line(Vector2(x, 0), Vector2(x, 720), Color(0.3, 0.2, 0.25), 2)
	draw_line(Vector2(LANE_X + 4 * LANE_W, 0), Vector2(LANE_X + 4 * LANE_W, 720), Color(0.3, 0.2, 0.25), 2)
	draw_rect(Rect2(LANE_X, JUDGE_Y - 4, LANE_W * 4, 8), Color(1, 0.8, 0.3, 0.6 + 0.4 * _judge_flash))

	# 노트
	var t := song_time_ms()
	for note in notes:
		var head_y: float = JUDGE_Y - (note["t_ms"] - t) * SCROLL
		var tail_y: float = JUDGE_Y - (note["t_ms"] + note["len_ms"] - t) * SCROLL
		if tail_y > 760.0 and head_y > 760.0:
			continue
		if head_y < -40.0:
			break
		if note["judged"] and not note["holding"]:
			continue
		var x: float = LANE_X + note["lane"] * LANE_W
		var color := _lane_color(note["lane"])
		if note["len_ms"] > 0.0:
			var top := tail_y
			var bottom := JUDGE_Y if note["holding"] else head_y
			draw_rect(Rect2(x + 22, top, LANE_W - 44, bottom - top), Color(color, 0.5))
		if not note["holding"]:
			draw_rect(Rect2(x + 6, head_y - 12, LANE_W - 12, 24), color)

	# 오른쪽 패널: 적과 HP
	draw_rect(Rect2(760, 120, 360, 300), enemy_color)
	_draw_bar(Vector2(760, 440), 360, enemy_hp / enemy_max_hp, Color(0.9, 0.2, 0.3))
	draw_rect(Rect2(760, 560, 360, 4), Color(0.4, 0.3, 0.35))
	_draw_bar(Vector2(760, 620), 360, player_hp / PLAYER_MAX_HP, Color(0.3, 0.8, 0.5))

	if _ended:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.75))  # 결과창 배경


func _draw_bar(pos: Vector2, width: float, ratio: float, color: Color) -> void:
	draw_rect(Rect2(pos, Vector2(width, 22)), Color(0.15, 0.1, 0.12))
	draw_rect(Rect2(pos, Vector2(width * clampf(ratio, 0.0, 1.0), 22)), color)
