extends Node2D
## 리듬 전투의 게임 규칙(HP, 결과창).
## 채보 재생, 입력, 판정, 노트 그리기는 C++ RhythmPlayfield가 한다.

signal finished(result: String)

const BASE_DAMAGE := 10.0
const PLAYER_MAX_HP := 100.0
## 적 HP를 정하지 않으면 (만점 피해량 x 이 비율)로 정한다
const AUTO_HP_RATIO := 0.7

var enemy_name := ""
var enemy_color := Color.INDIAN_RED
var enemy_max_hp := 0.0
var enemy_hp := 0.0
var enemy_attack := 10.0
var player_hp := PLAYER_MAX_HP

var combo := 0
var max_combo := 0
var counts := {"PERFECT": 0, "GREAT": 0, "GOOD": 0, "MISS": 0}
var _accuracy_sum := 0.0
var _judged_count := 0

var _chart_path := ""
var _chart_entry := ""
var _ended := false
var _result := ""
var _saved_vsync := DisplayServer.VSYNC_ENABLED

@onready var playfield: RhythmPlayfield = $Playfield
@onready var judge_label: Label = $UI/Judge
@onready var combo_label: Label = $UI/Combo
@onready var enemy_label: Label = $UI/EnemyName
@onready var result_label: Label = $UI/Result


## enemy: {"name", "color", "max_hp"(0이면 자동), "attack", "chart_path", "chart_entry"(osz 안의 .osu)}
func setup(enemy: Dictionary) -> void:
	enemy_name = enemy.get("name", "???")
	enemy_color = enemy.get("color", Color.INDIAN_RED)
	enemy_max_hp = float(enemy.get("max_hp", 0))
	enemy_attack = float(enemy.get("attack", 10))
	_chart_path = enemy["chart_path"]
	_chart_entry = enemy.get("chart_entry", "")


func _ready() -> void:
	# 입력 지연을 줄이기 위해 전투 중에는 수직 동기화를 끈다
	_saved_vsync = DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

	enemy_label.text = enemy_name
	result_label.hide()
	playfield.offset_ms = GameState.audio_offset_ms
	playfield.judged.connect(_on_judged)
	playfield.chart_finished.connect(_on_chart_finished)

	var chart := RhythmChart.load(_chart_path, _chart_entry)
	if chart.get_error() != "":
		_show_error(chart.get_error())
		return
	if not playfield.start(chart):
		_show_error("오디오(FMOD)를 시작할 수 없습니다. 출력 창의 오류를 확인하세요.")
		return
	if playfield.get_failed_sound_count() > 0:
		push_warning("소리 파일 %d개를 읽지 못했습니다: %s" % [playfield.get_failed_sound_count(), _chart_path])
	if enemy_max_hp <= 0.0:
		enemy_max_hp = _perfect_damage(playfield.get_max_judgments()) * AUTO_HP_RATIO
	enemy_hp = enemy_max_hp


func _exit_tree() -> void:
	DisplayServer.window_set_vsync_mode(_saved_vsync)


func _process(_delta: float) -> void:
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _result != "" and event.is_action_pressed("interact"):
		finished.emit(_result)


func _perfect_damage(judgments: int) -> float:
	var total := 0.0
	for c in range(1, judgments + 1):
		total += BASE_DAMAGE * (1.0 + minf(c, 100) * 0.01)
	return total


func _on_judged(judge: String, accuracy: float, _lane: int) -> void:
	if _ended:
		return
	counts[judge] += 1
	_judged_count += 1
	_accuracy_sum += accuracy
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
	result_label.text = "%s\n\n정확도 %.2f%%   최대 콤보 %d\nPERFECT %d  GREAT %d  GOOD %d  MISS %d\n\n[Z] 계속" % [
		"승리!" if result == "win" else "패배...", get_accuracy(), max_combo,
		counts["PERFECT"], counts["GREAT"], counts["GOOD"], counts["MISS"]]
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
	draw_rect(Rect2(760, 120, 360, 300), enemy_color)
	_draw_bar(Vector2(760, 440), 360, enemy_hp / maxf(enemy_max_hp, 1.0), Color(0.9, 0.2, 0.3))
	draw_rect(Rect2(760, 560, 360, 4), Color(0.4, 0.3, 0.35))
	_draw_bar(Vector2(760, 620), 360, player_hp / PLAYER_MAX_HP, Color(0.3, 0.8, 0.5))


func _draw_bar(pos: Vector2, width: float, ratio: float, color: Color) -> void:
	draw_rect(Rect2(pos, Vector2(width, 22)), Color(0.15, 0.1, 0.12))
	draw_rect(Rect2(pos, Vector2(width * clampf(ratio, 0.0, 1.0), 22)), color)
