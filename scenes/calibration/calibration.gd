extends CanvasLayer
## 싱크 보정 화면. 메트로놈에 맞춰 키를 누르면, 평균적으로 얼마나 늦게(또는 일찍) 누르는지 재서
## GameState.audio_offset_ms로 저장한다. 출력 장치 지연과 손 습관이 함께 보정된다.
## 사용법: await calibration.closed

signal closed

const CHART_PATH := "res://assets/calibration/calibration.bms"
const BEAT_MS := 500.0 # 120 BPM
const FIRST_BEAT := 4 # 앞 4박은 준비
const LAST_BEAT := 35
const MIN_TAPS := 8
const MAX_ERROR_MS := 250.0 # 이보다 벗어난 입력은 박자를 놓친 것으로 보고 버린다
const UNSTEADY_MS := 40.0 # 편차가 이보다 크면 다시 측정을 권한다

enum State { MEASURING, RESULT }

var _state := State.MEASURING
var _errors: Array[float] = []
var _value := 0.0
var _note := ""
var _saved_vsync := DisplayServer.VSYNC_ENABLED
var _saved_bgm_id := ""
var _saved_bgm_pos := 0.0
var _tap_keys := GameState.active_4k_keys()
var _result_ticks := 0

@onready var _playfield: RhythmPlayfield = $Playfield
@onready var _body: Label = $Panel/Body


func _ready() -> void:
	_saved_bgm_id = String(Game._bgm_id)
	_saved_bgm_pos = Game._bgm.get_playback_position() if Game._bgm.playing else 0.0
	Game.stop_bgm()
	# 전투와 같은 조건에서 재도록 수직 동기화를 끈다
	_saved_vsync = DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	# 노트는 쓰지 않고 소리와 곡 시간만 쓴다
	_playfield.hide()
	_playfield.set_process_input(false)
	# 출력 방식과 버퍼 크기에 따라 지연이 달라지므로 전투와 같은 값으로 잰다
	_playfield.audio_output_mode = GameState.audio_output_mode
	if "audio_device" in _playfield:
		_playfield.set("audio_device", GameState.audio_device)
	_playfield.dsp_buffer_size = GameState.dsp_buffer_size
	if "polling_rate_hz" in _playfield:
		_playfield.set("polling_rate_hz", GameState.polling_rate_hz)
	_playfield.chart_finished.connect(_on_chart_finished)
	_build_key_icons()
	_start()


## 현재 4K 키 배치에 맞는 ControllerIcons 키캡 아이콘 줄을 패널 하단에 표시한다
func _build_key_icons() -> void:
	if not PluginBridge.has_controller_icons():
		return
	var key_paths: Array = []
	for code in _tap_keys:
		var p := PluginBridge.key_icon_path(code)
		if not p.is_empty():
			key_paths.append(p)
	key_paths.append("key/space")
	var bar := Ui.hint_bar([
		[key_paths, "박자 입력", ""],
		["key/esc" if _tap_keys.has(KEY_X) else "cancel", "취소", "ESC" if _tap_keys.has(KEY_X) else "X"],
	], 16, ArcadeTheme.INK_MUTED, BoxContainer.ALIGNMENT_CENTER)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -54
	bar.offset_bottom = -18
	$Panel.add_child(bar)


func _exit_tree() -> void:
	if is_instance_valid(_playfield):
		_playfield.stop()
	DisplayServer.window_set_vsync_mode(_saved_vsync)
	if not _saved_bgm_id.is_empty():
		Game.play_bgm(_saved_bgm_id)
		if _saved_bgm_pos > 0.0 and Game._bgm.playing:
			Game._bgm.seek(_saved_bgm_pos)


func _start() -> void:
	_state = State.MEASURING
	_errors.clear()
	_value = GameState.audio_offset_ms
	_playfield.offset_ms = 0.0 # 보정 없이 잰 값이 그대로 보정값이 된다
	var chart := RhythmChart.load(CHART_PATH, "")
	if chart.get_error() != "" or not _playfield.start(chart):
		_show_result("메트로놈을 시작하지 못했습니다. %s" % chart.get_error())
		return
	_update_text()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	get_viewport().set_input_as_handled()
	if _state == State.MEASURING:
		if key.physical_keycode == KEY_SPACE or _tap_keys.has(key.physical_keycode):
			_tap(_playfield.get_song_time_ms())
		elif key.physical_keycode == KEY_X or key.physical_keycode == KEY_ESCAPE:
			closed.emit()
		return
	# Z나 X로 박자를 치던 사람이 한 번 더 눌러 결과를 못 보고 저장하거나 닫지 않게 한다
	if _tap_keys.has(key.physical_keycode) and Time.get_ticks_msec() - _result_ticks < 800:
		return
	var step := 10.0 if key.shift_pressed else 1.0
	match key.physical_keycode:
		KEY_LEFT:
			_value = clampf(_value - step, -250.0, 250.0)
		KEY_RIGHT:
			_value = clampf(_value + step, -250.0, 250.0)
		KEY_R:
			_start()
			return
		KEY_Z, KEY_ENTER:
			GameState.audio_offset_ms = _value
			GameState.save_settings()
			closed.emit()
			return
		KEY_X, KEY_ESCAPE:
			closed.emit()
			return
	_update_text()


func _tap(t: float) -> void:
	var beat := roundi(t / BEAT_MS)
	var error := t - beat * BEAT_MS
	if beat < FIRST_BEAT or beat > LAST_BEAT or absf(error) > MAX_ERROR_MS:
		return
	_errors.append(error)
	_update_text()


func _on_chart_finished() -> void:
	_playfield.stop()
	if _errors.size() < MIN_TAPS:
		_show_result("입력이 %d번뿐이라 잴 수 없습니다. 소리가 들리는지 확인하고 다시 해 보세요." % _errors.size())
		return
	var sorted := _errors.duplicate()
	sorted.sort()
	_value = roundf(sorted[sorted.size() / 2]) # 중앙값: 한두 번 크게 틀린 입력에 덜 흔들린다
	var spread := 0.0
	for e in _errors:
		spread += absf(e - _value)
	spread /= _errors.size()
	var note := "%d번 입력, 평균 편차 %.0fms" % [_errors.size(), spread]
	if spread > UNSTEADY_MS:
		note += "\n입력이 고르지 않습니다. 다시 측정하는 것을 권합니다."
	_show_result(note)


func _show_result(note: String) -> void:
	_state = State.RESULT
	_result_ticks = Time.get_ticks_msec()
	_note = note
	_update_text()


func _update_text() -> void:
	if _state == State.MEASURING:
		_body.text = "들리는 박자에 맞춰 %s 또는 스페이스를 누르세요.\n처음 4박은 준비, 이어서 32박을 잽니다.\n\n입력 %d / %d\n\n[%s] 취소" % [
			" ".join(GameState.active_4k_key_names()), _errors.size(), LAST_BEAT - FIRST_BEAT + 1, "ESC" if _tap_keys.has(KEY_X) else "X"]
	else:
		_body.text = "%s\n\n보정값  %+d ms   (지금 저장된 값 %+d ms)\n양수면 노트가 더 늦게 내려옵니다.\n\n[←→] 1ms 조정   [Z] 저장   [R] 다시 측정   [X] 취소" % [
			_note, roundi(_value), roundi(GameState.audio_offset_ms)]
