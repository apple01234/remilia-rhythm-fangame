extends CanvasLayer
## 너의 실력이 보여: 6명의 플레이를 15초 보고 고수 2명을 고른다.
## 판정 색: 금색 PERFECT, 초록 GREAT, 파랑 GOOD, 빨강 MISS
## closed(success: bool)

signal closed(success: bool)

const PLAYERS := 6
const LENGTH := 15.0
const BPM := 150.0
const COLORS := {"PERFECT": Color(1, 0.85, 0.3), "GREAT": Color(0.4, 0.9, 0.4), "GOOD": Color(0.4, 0.6, 1), "MISS": Color(1, 0.25, 0.25)}

var pros: Array = []
var _notes: Array = [] # [시간, 레인]
var _hits: Array = [] # 플레이어별 [노트마다 판정]
var _time := -1.5
var _picking := false
var _cursor := 0
var _picked: Array = []
@onready var _canvas := Control.new()
var _hint: Label


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var order := range(PLAYERS)
	order.shuffle()
	pros = [order[0], order[1]]
	var t := 0.0
	while t < LENGTH:
		_notes.append([t, rng.randi_range(0, 3)])
		t += 60.0 / BPM / (2 if rng.randf() < 0.6 else 1)
	for p in PLAYERS:
		var sd := 7.0 if p in pros else rng.randf_range(28.0, 55.0)
		var miss := 0.0 if p in pros else rng.randf_range(0.02, 0.06)
		var row := []
		for n in _notes:
			var err := absf(rng.randfn(0.0, sd))
			row.append("MISS" if rng.randf() < miss or err > 120 else ("PERFECT" if err <= 40 else ("GREAT" if err <= 80 else "GOOD")))
		_hits.append(row)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.02, 0.04, 0.97)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_draw_play)
	add_child(_canvas)
	_hint = Ui.label("6명의 플레이를 잘 보세요. 고수는 2명!", 22, Color(1, 0.85, 0.4))
	_hint.position = Vector2(40, 20)
	_hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	add_child(_hint)


func _process(delta: float) -> void:
	if not _picking:
		_time += delta
		if _time > LENGTH + 0.5:
			start_picking()
	_canvas.queue_redraw()


func start_picking() -> void:
	_picking = true
	_hint.text = "고수 2명을 고르세요  [←→] 이동  [Z] 고르기/취소  [X] 그만두기"


func _draw_play() -> void:
	for p in PLAYERS:
		var x0 := 60.0 + p * 200.0
		var w := 160.0
		var judge_y := 600.0
		_canvas.draw_rect(Rect2(x0, 80, w, 560), Color(0.12, 0.08, 0.1))
		_canvas.draw_rect(Rect2(x0, judge_y - 2, w, 4), Color(1, 0.8, 0.3))
		for i in _notes.size():
			var dt: float = _notes[i][0] - _time
			var lane_x: float = x0 + _notes[i][1] * w / 4.0
			if dt > 0 and dt < 1.2:
				_canvas.draw_rect(Rect2(lane_x + 3, judge_y - dt * 430 - 6, w / 4.0 - 6, 12), Color(0.95, 0.95, 0.95))
			elif dt <= 0 and dt > -0.25:
				var c: Color = COLORS[_hits[p][i]]
				c.a = 1.0 + dt * 4
				_canvas.draw_rect(Rect2(lane_x, judge_y - 14, w / 4.0, 28), c)
		var label := "%d번" % (p + 1)
		var col := Color.WHITE
		if _picking:
			if p in _picked:
				col = Color(1, 0.85, 0.3)
				label += " ✔"
			if p == _cursor:
				_canvas.draw_rect(Rect2(x0 - 6, 74, w + 12, 572), Color(1, 0.85, 0.3), false, 4)
		_canvas.draw_string(ThemeDB.fallback_font, Vector2(x0, 670), label, HORIZONTAL_ALIGNMENT_CENTER, w, 22, col)


func _input(event: InputEvent) -> void:
	if event.is_echo() or not event is InputEventKey or not event.pressed:
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed("cancel"):
		closed.emit(false)
	elif not _picking:
		return
	elif event.is_action_pressed("move_left"):
		_cursor = (_cursor + PLAYERS - 1) % PLAYERS
	elif event.is_action_pressed("move_right"):
		_cursor = (_cursor + 1) % PLAYERS
	elif event.is_action_pressed("interact"):
		pick(_cursor)


func pick(p: int) -> void:
	if p in _picked:
		_picked.erase(p)
	else:
		_picked.append(p)
	if _picked.size() == 2:
		var ok := _picked.has(pros[0]) and _picked.has(pros[1])
		_picking = false
		_time = -100.0
		_hint.text = ("정답! 고수는 %d번과 %d번이었습니다." if ok else "아쉽네요. 고수는 %d번과 %d번이었습니다.") % [pros[0] + 1, pros[1] + 1]
		await get_tree().create_timer(2.0).timeout
		closed.emit(ok)
