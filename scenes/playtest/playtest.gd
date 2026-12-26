extends CanvasLayer
## 이지투온/디맥 스타일 플레이테스트 자동 설정 창.
## 짧은 128 BPM 곡을 한 판 치면 평균 판정 오차, 손 편차, 추천 배속, DSP 버퍼를 계산해 한 번에 적용한다.

signal closed

const CHART_PATH := "res://assets/calibration/playtest.osz"
const A = preload("res://scenes/ui/arcade_theme.gd")

enum Phase { INTRO, PLAYING, SUMMARY }

var _phase := Phase.INTRO
var _errors: Array[float] = []
var _judged := 0
var _total_notes := 48
var _perfects := 0
var _misses := 0
var _frame_dts: Array[float] = []
var _rec_offset := 0.0
var _rec_speed := GameState.DEFAULT_DISPLAY_SPEED
var _rec_buffer := 256
var _rec_shape := 0
var _saved_vsync := DisplayServer.VSYNC_ENABLED
var _saved_bgm_id := ""
var _saved_bgm_pos := 0.0

var _title: Label
var _status: Label
var _summary_box: Panel
var _summary_label: Label
var _rec_list: ItemList
var _intro_box: Panel
var _intro_shape := 0
var _hud_info: Label

@onready var _playfield: RhythmPlayfield = $Playfield


func _ready() -> void:
	_saved_bgm_id = String(Game._bgm_id)
	_saved_bgm_pos = Game._bgm.get_playback_position() if Game._bgm.playing else 0.0
	Game.stop_bgm()
	_saved_vsync = DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_intro_shape = GameState.note_shape

	var bg := ColorRect.new()
	bg.color = Color(0.035, 0.024, 0.065, 0.96)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	move_child(bg, 0)

	_playfield.field_center_x = 380.0
	_playfield.field_width = 400.0
	_playfield.judge_y = 590.0 + GameState.judge_line_offset
	_playfield.scroll_speed = GameState.scroll_speed
	_playfield.offset_ms = 0.0 # 순수 입력 오차를 측정
	_playfield.volume = GameState.volume
	_playfield.note_skin = GameState.equipped_note_skin_index()
	_playfield.note_shape = _intro_shape
	_playfield.key_beam = GameState.key_beam
	_playfield.custom_keys = GameState.active_4k_keys()
	if "audio_output_mode" in _playfield:
		_playfield.set("audio_output_mode", GameState.audio_output_mode)
	if "audio_device" in _playfield:
		_playfield.set("audio_device", GameState.audio_device)
	if "dsp_buffer_size" in _playfield:
		_playfield.set("dsp_buffer_size", GameState.dsp_buffer_size)
	if "polling_rate_hz" in _playfield:
		_playfield.set("polling_rate_hz", GameState.polling_rate_hz)
	_playfield.judged.connect(_on_judged)
	_playfield.chart_finished.connect(_finish_test)

	_title = A.text(self, "플레이테스트 자동 설정", Rect2(640, 54, 580, 54), 34, A.GOLD)
	_status = A.text(self, "", Rect2(640, 114, 580, 64), 19, A.INK_MUTED)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hud_info = A.text(self, "", Rect2(640, 210, 580, 150), 22, A.INK)
	_hud_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_intro_box = Panel.new()
	_intro_box.position = Vector2(640, 230)
	_intro_box.size = Vector2(580, 320)
	_intro_box.add_theme_stylebox_override("panel", A.make_pixel_box(A.SURFACE, A.CRIMSON, 3))
	add_child(_intro_box)
	var intro_lbl := A.text(_intro_box, "20초 동안 내려오는 48개 노트를 편하게 쳐 보세요.\n끝나면 아래 항목을 자동으로 추천해 적용합니다:\n\n• 오디오 싱크 오프셋 (ms)\n• 손 반응에 맞춘 DJMAX 배속\n• 프레임 드랍 기준 DSP 버퍼 크기\n• 선택한 노트 모양 (BAR / CIRCLE)", Rect2(28, 28, 524, 210), 20, A.INK)
	intro_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var start_hint := A.text(_intro_box, "[Z] 테스트 시작   [←→] 노트 모양   [X] 닫기", Rect2(28, 260, 524, 38), 19, A.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	start_hint.name = "StartHint"

	_summary_box = Panel.new()
	_summary_box.position = Vector2(640, 200)
	_summary_box.size = Vector2(580, 440)
	_summary_box.add_theme_stylebox_override("panel", A.make_pixel_box(A.SURFACE, A.GOLD, 3))
	_summary_box.hide()
	add_child(_summary_box)
	_summary_label = A.text(_summary_box, "", Rect2(24, 20, 532, 230), 20, A.INK)
	_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rec_list = Ui.item_list(["추천 설정 한 번에 적용", "다시 플레이테스트", "적용하지 않고 닫기"])
	_rec_list.position = Vector2(24, 270)
	_rec_list.size = Vector2(532, 146)
	_summary_box.add_child(_rec_list)

	_refresh_intro_status()


func _exit_tree() -> void:
	if is_instance_valid(_playfield):
		_playfield.stop()
	DisplayServer.window_set_vsync_mode(_saved_vsync)
	if not _saved_bgm_id.is_empty():
		Game.play_bgm(_saved_bgm_id)
		if _saved_bgm_pos > 0.0 and Game._bgm.playing:
			Game._bgm.seek(_saved_bgm_pos)


func _refresh_intro_status() -> void:
	var shape_name: String = GameState.NOTE_SHAPES[_intro_shape]
	_status.text = "현재 키 배치: %s   |   선택 노트: %s   |   타격음 0%% 권장" % [GameState.active_4k_display(), shape_name]


func _process(delta: float) -> void:
	if _phase == Phase.PLAYING:
		_frame_dts.append(delta)
		if _frame_dts.size() > 600:
			_frame_dts.pop_front()
		var avg := _mean(_errors)
		_hud_info.text = "진행: %d / %d\n평균 오차: %+.1f ms\nPERFECT %d  /  MISS %d\n\n[1/2] 배속 조절 (%.1f)   [ESC] 중단" % [
			_judged, _total_notes, avg, _perfects, _misses, GameState.display_speed()]


func _start_play() -> void:
	if Game._bgm.playing or Game._showtime.playing:
		Game.stop_bgm()
	_phase = Phase.PLAYING
	_errors.clear()
	_frame_dts.clear()
	_judged = 0
	_perfects = 0
	_misses = 0
	_intro_box.hide()
	_summary_box.hide()
	_playfield.note_shape = _intro_shape
	_playfield.scroll_speed = GameState.scroll_speed
	_playfield.show()
	var entries := RhythmChart.list_osz_charts(CHART_PATH)
	var entry: String = entries[0] if not entries.is_empty() else ""
	var chart := RhythmChart.load(CHART_PATH, entry)
	if chart.get_error() != "" or not _playfield.start(chart):
		var err := chart.get_error()
		if err.is_empty():
			err = "오디오 시스템을 시작하지 못했습니다"
		_status.text = "테스트 채보를 열지 못했습니다: %s" % err
		_intro_box.show()
		_phase = Phase.INTRO
		return
	_total_notes = maxi(1, chart.get_note_count())
	if _playfield.get_failed_sound_count() > 0:
		_status.text = "주의: 테스트 음원을 불러오지 못해 무음으로 진행됩니다."
	else:
		_status.text = "음악에 맞춰 리듬을 타세요! (싱크 측정 중 — 타격음은 잠시 꺼집니다)"


func _on_judged(judge: String, accuracy: float, _lane: int) -> void:
	if _phase != Phase.PLAYING:
		return
	_judged += 1
	if accuracy > 0.0:
		if judge == "PERFECT":
			_perfects += 1
		var err := float(_playfield.get_last_hit_error_ms())
		if not is_nan(err) and absf(err) < 200.0:
			_errors.append(err)
	else:
		_misses += 1


func _finish_test() -> void:
	if _phase != Phase.PLAYING:
		return
	_phase = Phase.SUMMARY
	_playfield.stop()
	_hud_info.text = ""

	# 극단 이상치(상·하위 10%)를 제외한 평균 오차 -> 오디오 싱크 추천
	_rec_offset = clampf(roundf(_trimmed_mean(_errors) / 1.0), -250.0, 250.0)
	var spread := _stddev(_errors)
	# 편차가 작으면 빠른 배속(6.5), 보통이면 기본(6.0), 크면 조금 여유 있는 배속(5.0)
	if _errors.size() < 8:
		_rec_speed = GameState.display_speed()
	elif spread <= 18.0:
		_rec_speed = maxf(6.5, GameState.display_speed())
	elif spread <= 32.0:
		_rec_speed = clampf(GameState.display_speed(), 5.5, 6.5)
	else:
		_rec_speed = 5.0

	# 프레임 간격 기반 DSP 버퍼 추천
	var worst_dt := 0.0
	for d in _frame_dts:
		if d > worst_dt:
			worst_dt = d
	if worst_dt > 0.045:
		_rec_buffer = 512
	elif worst_dt > 0.025:
		_rec_buffer = 256
	else:
		_rec_buffer = 128

	_rec_shape = _intro_shape
	_summary_label.text = (
		"측정 완료!  (판정 %d개 / PERFECT %d / MISS %d)\n"
		+ "평균 입력 오차: %+.1f ms   (편차 ±%.1f ms)\n\n"
		+ "추천 적용 값:\n"
		+ "  • 오디오 싱크 오프셋 : %+d ms\n"
		+ "  • DJMAX 배속         : %.1f\n"
		+ "  • DSP 버퍼 크기      : %d samples\n"
		+ "  • 노트 모양          : %s"
	) % [
		_judged, _perfects, _misses,
		_trimmed_mean(_errors), spread,
		roundi(_rec_offset), _rec_speed, _rec_buffer, GameState.NOTE_SHAPES[_rec_shape]
	]
	_status.text = "추천 설정을 적용하면 바로 게임 전체에 저장됩니다."
	_summary_box.show()
	_rec_list.select(0)
	_rec_list.grab_focus()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.is_echo():
		return
	var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if _phase == Phase.INTRO:
		if event.is_action_pressed("move_left") or event.is_action_pressed("move_right"):
			_intro_shape = posmod(_intro_shape + 1, GameState.NOTE_SHAPES.size())
			_playfield.note_shape = _intro_shape
			_refresh_intro_status()
			Game.play_sfx("cursor", -4.0)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("interact"):
			Game.play_sfx("confirm", -3.0)
			_start_play()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("cancel"):
			Game.play_sfx("cancel", -3.0)
			closed.emit()
			get_viewport().set_input_as_handled()
	elif _phase == Phase.PLAYING:
		if code == KEY_1 or code == KEY_MINUS:
			GameState.step_scroll_speed(-1)
			_playfield.scroll_speed = GameState.scroll_speed
			get_viewport().set_input_as_handled()
		elif code == KEY_2 or code == KEY_EQUAL:
			GameState.step_scroll_speed(1)
			_playfield.scroll_speed = GameState.scroll_speed
			get_viewport().set_input_as_handled()
		elif code == KEY_ESCAPE:
			_finish_test()
			get_viewport().set_input_as_handled()
	elif _phase == Phase.SUMMARY:
		if event.is_action_pressed("interact"):
			get_viewport().set_input_as_handled()
			var sel := _rec_list.get_selected_items()
			var idx: int = sel[0] if not sel.is_empty() else 0
			match idx:
				0:
					GameState.audio_offset_ms = _rec_offset
					GameState.scroll_speed = _rec_speed * GameState.SPEED_PX_PER_UNIT
					GameState.dsp_buffer_size = _rec_buffer
					GameState.note_shape = _rec_shape
					GameState.save_settings()
					Game.play_sfx("autosave", -4.0)
					Dialogue.toast("플레이테스트 추천 설정 적용 완료!")
					closed.emit()
				1:
					Game.play_sfx("confirm", -3.0)
					_start_play()
				_:
					Game.play_sfx("cancel", -3.0)
					closed.emit()
		elif event.is_action_pressed("cancel"):
			Game.play_sfx("cancel", -3.0)
			closed.emit()
			get_viewport().set_input_as_handled()


static func _mean(arr: Array[float]) -> float:
	if arr.is_empty():
		return 0.0
	var s := 0.0
	for v in arr:
		s += v
	return s / float(arr.size())


static func _trimmed_mean(arr: Array[float]) -> float:
	if arr.is_empty():
		return 0.0
	var sorted := arr.duplicate()
	sorted.sort()
	var trim := int(floor(sorted.size() * 0.1))
	var start := trim
	var end := sorted.size() - trim
	if end <= start:
		return _mean(arr)
	var s := 0.0
	for i in range(start, end):
		s += sorted[i]
	return s / float(end - start)


static func _stddev(arr: Array[float]) -> float:
	if arr.size() < 2:
		return 0.0
	var m := _mean(arr)
	var s := 0.0
	for v in arr:
		var d := v - m
		s += d * d
	return sqrt(s / float(arr.size() - 1))
