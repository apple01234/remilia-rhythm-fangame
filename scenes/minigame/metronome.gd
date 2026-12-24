extends CanvasLayer
## 박자 감각 테스트: 소리 없이 화면의 BPM에 맞춰 17번 누른다. 누른 간격으로 BPM을 계산해 오차를 본다.
## closed(result): {"bpm": 목표, "measured": 잰 값, "error": 오차 비율}. 취소하면 빈 딕셔너리

signal closed(result: Dictionary)

const TAPS := 17
const BPMS := [96, 110, 124, 138, 150, 166, 180]

var target := 0
var _times: Array[float] = []
var _done := false
var _done_ticks := 0
var _text: Label
var _tap_keys := GameState.active_4k_keys()


func _ready() -> void:
	Game.pause_music_for(self)
	target = BPMS.pick_random()
	var v := Ui.make_panel(self, Rect2(240, 120, 800, 460), "박자 감각 테스트")
	_text = Ui.label("", 26)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_text)
	v.add_child(Ui.label("[%s스페이스 / %s] 누르기   [%s] 그만두기" % ["" if _tap_keys.has(KEY_Z) else "Z / ", " ".join(GameState.active_4k_key_names()), "ESC" if _tap_keys.has(KEY_X) else "X"], 16, Color(0.8, 0.8, 0.8)))
	_update()


func _update() -> void:
	_text.text = "목표  %d BPM\n\n소리는 없습니다. 머릿속 메트로놈으로 %d번 누르세요.\n\n%d / %d" % [target, TAPS, _times.size(), TAPS]


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	get_viewport().set_input_as_handled()
	if _done:
		# 박자를 치던 손이 한 번 더 눌러 결과를 못 보고 닫지 않게 한다
		if Time.get_ticks_msec() - _done_ticks < 800:
			return
		if event.is_action_pressed("interact") or event.is_action_pressed("cancel"):
			closed.emit(_result())
		return
	# X가 레인 키인 배치에서는 X를 박자로 받고, 그만두기는 ESC로만 한다
	if event.is_action_pressed("interact") or _tap_keys.has(key.physical_keycode):
		tap(Time.get_ticks_usec() / 1000.0)
	elif event.is_action_pressed("cancel"):
		closed.emit({})


## 누른 시각(ms). 테스트에서 직접 부를 수 있다
func tap(ms: float) -> void:
	_times.append(ms)
	if _times.size() < TAPS:
		_update()
		return
	_done = true
	_done_ticks = Time.get_ticks_msec()
	var r := _result()
	var grade := "대성공!" if r["error"] <= 0.02 else ("성공" if r["error"] <= 0.05 else "실패...")
	_text.text = "목표 %d BPM\n당신의 BPM %.1f (오차 %.1f%%)\n\n%s\n\n[Z] 확인" % [target, r["measured"], r["error"] * 100.0, grade]


func _result() -> Dictionary:
	if _times.size() < TAPS:
		return {}
	var measured := 60000.0 * (TAPS - 1) / (_times[-1] - _times[0])
	return {"bpm": target, "measured": measured, "error": absf(measured - target) / target}
