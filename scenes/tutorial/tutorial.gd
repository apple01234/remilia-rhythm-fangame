extends CanvasLayer
## 5단계 인터랙티브 튜토리얼:
## 1) 키 배치 & 판정선 소개  2) 일반 노트 연습  3) 롱노트 연습
## 4) 승패 규칙 안내         5) 기믹 예고 & 플레이테스트 자동 설정 안내

signal closed

const CHART_PATH := "res://assets/tutorial/tutorial.osz"
const PLAYTEST_SCENE := preload("res://scenes/playtest/playtest.tscn")
const A = preload("res://scenes/ui/arcade_theme.gd")

const STEP_NAMES := [
	"1. 키 배치",
	"2. 일반 노트",
	"3. 롱노트",
	"4. 승패 규칙",
	"5. 기믹·자동설정",
]
const LANE_X := 180.0
const LANE_W := 400.0
const STEP2_GOAL := 6
const STEP3_GOAL := 6

enum SubPhase { BRIEF, PLAY, RESULT }

var _advance_in := 0.0
var _step := 0 # 0..4
var _sub := SubPhase.BRIEF
var _busy_child := false
var _closing := false
var _saved_vsync := DisplayServer.VSYNC_ENABLED
var _speed_dirty := false

# Step 1 키 확인 상태
var _lane_codes := PackedInt32Array()
var _lane_names := PackedStringArray()
var _key_checked := [false, false, false, false]
var _key_flash := [0.0, 0.0, 0.0, 0.0]

# Step 2 / Step 3 실시간 플레이 상태
var _hits := 0
var _perfects := 0
var _misses := 0
var _judged := 0
var _total_judgments := 12
var _judge_text := ""
var _judge_color := Color.WHITE
var _judge_timer := 0.0
var _hit_flash := [0.0, 0.0, 0.0, 0.0]
var _hit_flash_col := [Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]
var _clock := 0.0

var _step_pills: Array[Label] = []
var _overlay: Node2D
var _guide_title: Label
var _guide_body: Label
var _live_box: PanelContainer
var _live_lbl: Label
var _hint_lbl: Label
var _finish_list: ItemList

@onready var _playfield: RhythmPlayfield = $Playfield


func _ready() -> void:
	Game.pause_music_for(self)
	_saved_vsync = DisplayServer.window_get_vsync_mode()
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

	_lane_codes = GameState.active_4k_keys()
	_lane_names = GameState.active_4k_key_names()

	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.028, 0.072, 0.97)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	move_child(bg, 0)

	_configure_playfield()

	# 레인 위 커스텀 가이드/이펙트/다이어그램 오버레이
	_overlay = Node2D.new()
	_overlay.z_index = 5
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)

	_build_ui()
	_enter_step(0)


func _exit_tree() -> void:
	if is_instance_valid(_playfield):
		_playfield.stop()
	if _speed_dirty:
		GameState.save_settings()
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(_saved_vsync)


func _configure_playfield() -> void:
	_playfield.field_center_x = LANE_X + LANE_W * 0.5
	_playfield.field_width = LANE_W
	_playfield.judge_y = 590.0 + GameState.judge_line_offset
	_playfield.scroll_speed = GameState.scroll_speed
	_playfield.offset_ms = GameState.audio_offset_ms
	_playfield.volume = GameState.volume
	if "visual_offset_ms" in _playfield:
		_playfield.set("visual_offset_ms", GameState.visual_offset_ms)
	if "note_skin" in _playfield:
		_playfield.set("note_skin", GameState.equipped_note_skin_index())
	if "note_shape" in _playfield:
		var use_circle := GameState.note_shape == 1 or GameState.equipped_note_skin == "note_circle_prism"
		_playfield.set("note_shape", 1 if use_circle else 0)
	if "key_beam" in _playfield:
		_playfield.set("key_beam", GameState.key_beam)
	if "custom_keys" in _playfield:
		_playfield.set("custom_keys", _lane_codes)
	if "audio_output_mode" in _playfield:
		_playfield.set("audio_output_mode", GameState.audio_output_mode)
	if "audio_device" in _playfield:
		_playfield.set("audio_device", GameState.audio_device)
	if "dsp_buffer_size" in _playfield:
		_playfield.set("dsp_buffer_size", GameState.dsp_buffer_size)
	if "polling_rate_hz" in _playfield:
		_playfield.set("polling_rate_hz", GameState.polling_rate_hz)
	_playfield.judged.connect(_on_judged)
	_playfield.chart_finished.connect(_on_chart_finished)
	_playfield.hide()


func _build_ui() -> void:
	# 상단 단계 진행 바
	var bar_bg := Panel.new()
	bar_bg.position = Vector2(36, 16)
	bar_bg.size = Vector2(1208, 46)
	bar_bg.add_theme_stylebox_override("panel", A.make_pixel_box(A.SURFACE, A.BORDER, 2))
	add_child(bar_bg)

	var hbox := HBoxContainer.new()
	hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hbox.offset_left = 14
	hbox.offset_right = -14
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 12)
	bar_bg.add_child(hbox)

	for i in STEP_NAMES.size():
		var pill := Label.new()
		pill.text = STEP_NAMES[i]
		pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pill.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pill.add_theme_font_size_override("font_size", 16)
		hbox.add_child(pill)
		_step_pills.append(pill)

	# 우측 가이드 패널
	var right_panel := PanelContainer.new()
	right_panel.position = Vector2(636, 82)
	right_panel.size = Vector2(608, 600)
	right_panel.add_theme_stylebox_override("panel", A.make_pixel_box(A.SURFACE, A.CRIMSON, 3))
	add_child(right_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	right_panel.add_child(v)

	# 화자 헤더 (사돌이)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	v.add_child(header)

	var lion_tex := A.sprite("portraits", "lion")
	if lion_tex != null:
		var pframe := Panel.new()
		pframe.custom_minimum_size = Vector2(76, 76)
		pframe.add_theme_stylebox_override("panel", A.make_pixel_box(A.BASE, A.GOLD, 2))
		header.add_child(pframe)
		var portrait := TextureRect.new()
		portrait.texture = lion_tex
		portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		portrait.offset_left = 4
		portrait.offset_top = 4
		portrait.offset_right = -4
		portrait.offset_bottom = -4
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pframe.add_child(portrait)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.alignment = BoxContainer.ALIGNMENT_CENTER
	title_col.add_theme_constant_override("separation", 4)
	header.add_child(title_col)

	var speaker := Ui.label("사돌이의 4K 리듬 교실", 16, A.GOLD)
	title_col.add_child(speaker)
	_guide_title = Ui.label("", 26, A.INK)
	title_col.add_child(_guide_title)

	var sep := ColorRect.new()
	sep.color = A.BORDER
	sep.custom_minimum_size = Vector2(0, 2)
	v.add_child(sep)

	_guide_body = Ui.label("", 20, A.INK)
	_guide_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_guide_body)

	_live_box = PanelContainer.new()
	_live_box.add_theme_stylebox_override("panel", A.make_pixel_box(A.BASE, A.BORDER, 2))
	v.add_child(_live_box)
	_live_lbl = Ui.label("", 19, A.GOLD)
	_live_box.add_child(_live_lbl)

	_finish_list = Ui.item_list([
		"튜토리얼 마치고 돌아가기",
		"플레이테스트 자동 설정 바로 해보기",
		"처음부터 다시 연습하기",
	])
	_finish_list.custom_minimum_size = Vector2(0, 148)
	_finish_list.hide()
	_finish_list.item_selected.connect(func(_i: int): Game.play_sfx("cursor", -4.0))
	_finish_list.item_activated.connect(func(_i: int): _activate_finish_choice())
	v.add_child(_finish_list)

	_hint_lbl = Ui.label("", 17, A.GOLD)
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_hint_lbl)


func _update_step_pills() -> void:
	for i in _step_pills.size():
		var p := _step_pills[i]
		if i == _step:
			p.add_theme_color_override("font_color", A.BG_SHADOW)
			p.add_theme_stylebox_override("normal", A.make_stamp(A.GOLD))
		elif i < _step:
			p.add_theme_color_override("font_color", A.MINT)
			p.add_theme_stylebox_override("normal", A.make_stamp(Color(0.14, 0.24, 0.22, 0.85)))
		else:
			p.add_theme_color_override("font_color", A.INK_MUTED)
			p.add_theme_stylebox_override("normal", A.make_stamp(A.BASE))


func _enter_step(step_idx: int) -> void:
	_advance_in = 0.0
	_step = clampi(step_idx, 0, 4)
	_sub = SubPhase.BRIEF
	_playfield.stop()
	_playfield.hide()
	_finish_list.hide()
	_judge_timer = 0.0
	_update_step_pills()

	if _step in [1, 2]:
		_advance_in = 7.0
	elif _step == 3:
		_advance_in = 15.0
	var key_str := GameState.key_text(_lane_names)
	match _step:
		0:
			_key_checked = [false, false, false, false]
			_key_flash = [0.0, 0.0, 0.0, 0.0]
			_guide_title.text = "STEP 1. 키 배치 & 판정선"
			_guide_body.text = (
				"반가워! 실전에 들어가기 전에 4키 기본기부터 같이 몸 풀어 보자.\n\n"
				+ "지금 설정된 4K 키는 %s 야.\n"
				+ "위에서 내려오는 노트가 아래 빨간 판정선에 딱 닿는 순간, 그 레인 키를 누르면 돼!\n\n"
				+ "먼저 왼쪽 4개 레인 키를 한 번씩 눌러 볼래? 불이 다 들어오면 바로 넘어갈 수 있어."
			) % key_str
			_live_box.show()
			_refresh_step1_live()
		1:
			_guide_title.text = "STEP 2. 일반 노트 연습"
			_guide_body.text = (
				"이제 진짜 음악에 맞춰 노트가 내려와!\n\n"
				+ "총 12개의 일반 노트가 천천히 내려올 거야.\n"
				+ "판정선에 맞춰서 %d개 이상만 맞히면 통과!\n\n"
				+ "노트 속도가 빠르거나 느리면 치는 도중 [1] / [2] 키로 바로 조절할 수 있어."
			) % STEP2_GOAL
			_live_box.show()
			_live_lbl.text = "현재 키: %s   |   배속: %.1f\n7초 뒤 자동으로 연습을 시작해!" % [key_str, GameState.display_speed()]
			_hint_lbl.text = "[Z] 바로 시작   |   [1/2] 배속 조절   |   [X / ESC] 나가기"
		2:
			_guide_title.text = "STEP 3. 롱노트 연습"
			_guide_body.text = (
				"이번엔 길게 꼬리가 달린 롱노트야!\n\n"
				+ "머리 부분이 판정선에 닿을 때 누른 다음,\n"
				+ "꼬리 끝이 판정선을 지나갈 때까지 꾹 누르고 있다가 떼면 돼.\n\n"
				+ "중간에 너무 일찍 떼면 MISS가 나니까, 끝까지 버티는 감각을 익혀 보자!"
			)
			_live_box.show()
			_live_lbl.text = "총 6개의 롱노트 (머리 + 꼬리 12판정, 목표 %d개 이상)\n7초 뒤 자동 시작!" % STEP3_GOAL
			_hint_lbl.text = "[Z] 바로 시작   |   [1/2] 배속 조절   |   [X / ESC] 나가기"
		3:
			_guide_title.text = "STEP 4. 리듬 배틀 승패 규칙"
			_guide_body.text = (
				"실전 배틀의 승패 규칙은 딱 두 가지만 기억하면 돼!\n\n"
				+ "1. 승리 조건 (적 HP 0% 격파)\n"
				+ "   곡이 끝날 때 내 정확도가 목표 정확도 이상이면\n"
				+ "   상대 HP가 0%가 되면서 깔끔하게 승리!\n\n"
				+ "2. 패배 조건 (폭사)\n"
				+ "   노트를 놓칠(MISS) 때마다 내 HP가 깎여.\n"
				+ "   내 HP가 0이 되면 곡이 끝나기 전에 바로 폭사하니까 조심해!"
			)
			_live_box.show()
			_live_lbl.text = "TIP: 연속으로 맞히면 RUSH 게이지가 최대 x5까지 올라가!"
			_hint_lbl.text = "15초 뒤 자동 진행   |   [Z] 바로 다음 단계   |   [ESC] 나가기"
		4:
			_guide_title.text = "STEP 5. 기믹 예고 & 자동 보정"
			_guide_body.text = (
				"마지막으로 알아두면 진짜 편한 꿀팁 두 가지!\n\n"
				+ "• 보스 기믹 예고 (3~5초 전 경고)\n"
				+ "  배속 변화나 시야 제한 같은 보스 기믹은 발동 3~5초 전에\n"
				+ "  화면 위 경고 배너와 효과음으로 미리 알려 줘.\n\n"
				+ "• 플레이테스트 자동 싱크 / 배속 보정\n"
				+ "  박자가 밀리거나 배속이 어색하면 [설정]이나 마을 [조율 단말기]의\n"
				+ "  플레이테스트를 돌려 봐! 20초만 치면 알아서 딱 맞춰 줘."
			)
			_live_box.hide()
			_finish_list.show()
			_finish_list.select(0)
			_finish_list.grab_focus()
			_hint_lbl.text = "[↑↓] 선택   |   [Z] 확인   |   [X / ESC] 나가기"

	_overlay.queue_redraw()


func _refresh_step1_live() -> void:
	var done := 0
	var parts := PackedStringArray()
	for i in 4:
		if _key_checked[i]:
			done += 1
			parts.append("[%s ✓]" % _lane_names[i])
		else:
			parts.append("[%s]" % _lane_names[i])
	if done >= 4:
		_live_lbl.text = "확인 완료: %s\n감 잡았지? 바로 일반 노트 연습으로 넘어가자!" % "  ".join(parts)
		_live_lbl.add_theme_color_override("font_color", A.MINT)
		_hint_lbl.text = "잠시 후 일반 노트 연습으로   |   [ESC] 나가기"
	else:
		_live_lbl.text = "키 확인 (%d / 4):  %s" % [done, "  ".join(parts)]
		_live_lbl.add_theme_color_override("font_color", A.GOLD)
		var exit_txt := "[ESC] 나가기" if _x_is_lane_key() else "[X / ESC] 나가기"
		_hint_lbl.text = "4개 키를 눌러 보세요  |  [Enter] 건너뛰기  |  %s" % exit_txt


func _start_practice() -> void:
	var entry_name := "step2_tap.osu" if _step == 1 else "step3_ln.osu"
	var goal := STEP2_GOAL if _step == 1 else STEP3_GOAL
	_advance_in = 0.0
	_sub = SubPhase.PLAY
	_hits = 0
	_perfects = 0
	_misses = 0
	_judged = 0
	_judge_timer = 0.0
	_hit_flash = [0.0, 0.0, 0.0, 0.0]
	_playfield.scroll_speed = GameState.scroll_speed
	_playfield.show()

	var chart := RhythmChart.load(CHART_PATH, entry_name)
	if chart.get_error() != "" or not _playfield.start(chart):
		var err := chart.get_error()
		if err.is_empty():
			err = "오디오 장치를 열지 못했습니다"
		_playfield.hide()
		_sub = SubPhase.RESULT
		_live_lbl.text = "연습 채보를 시작하지 못했어요: %s\n[N]으로 다음 단계로 넘어갈 수 있어요." % err
		_hint_lbl.text = "[Z] 재시도   |   [N] 다음 단계   |   [ESC] 나가기"
		return

	_total_judgments = maxi(1, _playfield.get_max_judgments())
	_refresh_play_live(goal)
	_hint_lbl.text = "[1/2] 배속 조절 (%.1f)   |   [ESC] 튜토리얼 나가기" % GameState.display_speed()


func _refresh_play_live(goal: int) -> void:
	var mode_txt := "일반 노트" if _step == 1 else "롱노트"
	_live_lbl.add_theme_color_override("font_color", A.MINT if _hits >= goal else A.GOLD)
	_live_lbl.text = (
		"%s 연습 진행: %d / %d\n"
		+ "명중: %d개 (목표 %d개)   |   PERFECT %d   MISS %d\n"
		+ "현재 배속: %.1f"
	) % [mode_txt, _judged, _total_judgments, _hits, goal, _perfects, _misses, GameState.display_speed()]


func _on_judged(judge: String, accuracy: float, lane: int) -> void:
	if _sub != SubPhase.PLAY:
		return
	_judged += 1
	var col := Color(0.55, 0.55, 0.62)
	if accuracy > 0.0:
		_hits += 1
		if judge == "PERFECT":
			_perfects += 1
			col = Color(1.0, 0.35, 0.45)
			Game.play_sfx("hit_perfect", -6.0)
		elif accuracy >= 0.8:
			col = A.GOLD
			Game.play_sfx("hit_great", -6.0)
		else:
			col = Color(0.55, 0.88, 1.0)
			Game.play_sfx("hit_great", -8.0)
		_judge_text = "%d%%" % roundi(accuracy * 100.0)
	else:
		_misses += 1
		_judge_text = "MISS"
		Game.play_sfx("hit_miss", -6.0)

	_judge_color = col
	_judge_timer = 0.45
	if lane >= 0 and lane < 4:
		_hit_flash[lane] = 0.24
		_hit_flash_col[lane] = col

	var goal := STEP2_GOAL if _step == 1 else STEP3_GOAL
	_refresh_play_live(goal)
	_overlay.queue_redraw()


func _on_chart_finished() -> void:
	if _sub != SubPhase.PLAY:
		return
	_playfield.stop()
	_sub = SubPhase.RESULT
	var goal := STEP2_GOAL if _step == 1 else STEP3_GOAL
	var passed := _hits >= goal
	if passed:
		_advance_in = 3.0
	Game.play_sfx("puzzle_ok" if passed else "cancel", -3.0)

	if _step == 1:
		if passed:
			_guide_body.text = (
				"오, 깔끔한데? 리듬감 살아 있네!\n\n"
				+ "일반 노트는 이렇게 판정선에 딱 맞춰서 치면 돼.\n"
				+ "이제 다음 단계에서 롱노트도 손에 익혀 보자!"
			)
			_live_lbl.add_theme_color_override("font_color", A.MINT)
			_live_lbl.text = "통과!  명중 %d / %d  (PERFECT %d, MISS %d)" % [_hits, _total_judgments, _perfects, _misses]
			_hint_lbl.text = "3초 뒤 자동 진행  |  [Z] 다음  |  [R] 재도전  |  [ESC] 종료"
		else:
			_guide_body.text = (
				"아깝다! 조금 빠르거나 늦게 눌렀을 수도 있어.\n\n"
				+ "판정선보다 노트가 너무 빨라 보이면 [1] 키로 배속을 살짝 낮춰서 다시 쳐 봐!\n"
				+ "바로 한 번 더 해 볼래?"
			)
			_live_lbl.add_theme_color_override("font_color", A.RED)
			_live_lbl.text = "아쉬워요!  명중 %d / %d  (목표 %d개)" % [_hits, _total_judgments, goal]
			_hint_lbl.text = "[Z / R] 다시 연습   |   [N] 다음 단계로   |   [X / ESC] 나가기"
	elif _step == 2:
		if passed:
			_guide_body.text = (
				"완벽해! 롱노트 감각 제대로 잡았네.\n\n"
				+ "실전에서도 긴 노트가 나오면 당황하지 말고 꼬리 끝까지 꾹 누르고 있으면 돼!\n"
				+ "이제 승패 규칙만 확인하면 준비 끝이야."
			)
			_live_lbl.add_theme_color_override("font_color", A.MINT)
			_live_lbl.text = "통과!  판정 성공 %d / %d  (PERFECT %d, MISS %d)" % [_hits, _total_judgments, _perfects, _misses]
			_hint_lbl.text = "3초 뒤 자동 진행  |  [Z] 다음  |  [R] 재도전  |  [ESC] 종료"
		else:
			_guide_body.text = (
				"롱노트는 머리를 누른 뒤 꼬리 끝까지 손을 떼지 않는 게 포인트야!\n\n"
				+ "레인에 불이 켜져 있는 동안 꾹 유지해 봐.\n"
				+ "한 번 더 연습해 볼래?"
			)
			_live_lbl.add_theme_color_override("font_color", A.RED)
			_live_lbl.text = "아쉬워요!  판정 성공 %d / %d  (목표 %d개)" % [_hits, _total_judgments, goal]
			_hint_lbl.text = "[Z / R] 다시 연습   |   [N] 다음 단계로   |   [X / ESC] 나가기"
	_overlay.queue_redraw()


func _process(delta: float) -> void:
	if _advance_in > 0.0 and not _closing:
		_advance_in -= delta
		if _advance_in <= 0.0:
			if _step in [1, 2] and _sub == SubPhase.BRIEF:
				_start_practice()
			else:
				_enter_step(_step + 1)
	_clock += delta
	var dirty := false
	for i in 4:
		if _key_flash[i] > 0.0:
			_key_flash[i] = maxf(0.0, _key_flash[i] - delta)
			dirty = true
		if _hit_flash[i] > 0.0:
			_hit_flash[i] = maxf(0.0, _hit_flash[i] - delta)
			dirty = true
	if _judge_timer > 0.0:
		_judge_timer = maxf(0.0, _judge_timer - delta)
		dirty = true
	if _step in [0, 3, 4] or (_sub == SubPhase.PLAY and _step == 2):
		dirty = true
	if dirty:
		_overlay.queue_redraw()


func _draw_overlay() -> void:
	var font := ThemeDB.fallback_font
	var judge_y := _playfield.judge_y

	# Steps 0, 1, 2: 왼쪽 4K 레인 가이드 & 실시간 피드백
	if _step <= 2:
		var lane_w := LANE_W / 4.0
		if not _playfield.visible:
			# 정지 상태에서도 4K 레인과 판정선을 깔끔하게 보여 준다
			_overlay.draw_rect(Rect2(LANE_X - 6, 78, LANE_W + 12, 608), A.BORDER)
			_overlay.draw_rect(Rect2(LANE_X, 82, LANE_W, 600), Color(0.07, 0.05, 0.11, 0.96))
			for i in range(1, 4):
				_overlay.draw_line(Vector2(LANE_X + i * lane_w, 82), Vector2(LANE_X + i * lane_w, 682), Color(0.28, 0.22, 0.36, 0.7), 2.0)
			# Step 2/3 설명용 예시 노트 프리뷰
			if _step == 1 and _sub == SubPhase.BRIEF:
				for i in 4:
					var ny := judge_y - 90.0 - i * 86.0
					var nc := A.CRIMSON if i in [1, 2] else Color(0.92, 0.90, 0.98)
					_overlay.draw_rect(Rect2(LANE_X + i * lane_w + 8, ny, lane_w - 16, 20), nc)
			elif _step == 2 and _sub == SubPhase.BRIEF:
				var lx := LANE_X + lane_w + 10
				_overlay.draw_rect(Rect2(lx, judge_y - 260, lane_w - 20, 190), Color(A.GOLD, 0.55))
				_overlay.draw_rect(Rect2(lx, judge_y - 260, lane_w - 20, 190), A.GOLD, false, 2.0)
				_overlay.draw_rect(Rect2(lx - 2, judge_y - 80, lane_w - 16, 20), A.GOLD)
				_overlay.draw_string(font, Vector2(lx - 4, judge_y - 270), "끝까지 꾹!", HORIZONTAL_ALIGNMENT_CENTER, lane_w, 17, A.GOLD)
			# 빨간 판정선
			_overlay.draw_rect(Rect2(LANE_X, judge_y - 4, LANE_W, 8), A.CRIMSON)
			_overlay.draw_rect(Rect2(LANE_X, judge_y - 1, LANE_W, 2), Color(1.0, 0.88, 0.88))

		# Step 1 키 입력 빔 & 키캡 표시
		if _step == 0:
			var pulse := 0.65 + 0.35 * sin(_clock * 5.0)
			_overlay.draw_string(font, Vector2(LANE_X, judge_y - 26), "▼ 여기가 판정선! 노트가 닿을 때 눌러요 ▼", HORIZONTAL_ALIGNMENT_CENTER, LANE_W, 16, Color(A.GOLD, pulse))
			for i in 4:
				var x0 := LANE_X + i * lane_w
				if _key_flash[i] > 0.0:
					var a := clampf(_key_flash[i] / 0.35, 0.0, 1.0)
					_overlay.draw_rect(Rect2(x0 + 2, 120, lane_w - 4, judge_y - 120), Color(A.MINT, 0.32 * a))
				var cap_col := Color(0.18, 0.58, 0.44) if _key_checked[i] else A.SURFACE_ALT
				var border_col := A.MINT if _key_checked[i] else A.GOLD
				_overlay.draw_rect(Rect2(x0 + 10, judge_y + 14, lane_w - 20, 56), cap_col)
				_overlay.draw_rect(Rect2(x0 + 10, judge_y + 14, lane_w - 20, 56), border_col, false, 2.0)
				var label_txt := "%s ✓" % _lane_names[i] if _key_checked[i] else _lane_names[i]
				_overlay.draw_string(font, Vector2(x0 + 10, judge_y + 50), label_txt, HORIZONTAL_ALIGNMENT_CENTER, lane_w - 20, 24, Color.WHITE)
		else:
			# Step 2/3 플레이 중 키캡 & 히트 플래시 & 홀드 표시
			for i in 4:
				var x0 := LANE_X + i * lane_w
				if _hit_flash[i] > 0.0:
					var a := clampf(_hit_flash[i] / 0.24, 0.0, 1.0)
					_overlay.draw_rect(Rect2(x0 + 2, judge_y - 34, lane_w - 4, 68), Color(_hit_flash_col[i], 0.36 * a))
				var holding := _sub == SubPhase.PLAY and _playfield.is_lane_holding(i)
				if holding:
					_overlay.draw_rect(Rect2(x0 + 2, 110, lane_w - 4, judge_y - 110), Color(A.GOLD, 0.16))
					_overlay.draw_string(font, Vector2(x0, judge_y - 44), "HOLD!", HORIZONTAL_ALIGNMENT_CENTER, lane_w, 18, A.GOLD)
				_overlay.draw_rect(Rect2(x0 + 12, judge_y + 14, lane_w - 24, 42), A.GOLD if holding else Color(0.12, 0.09, 0.18, 0.92))
				_overlay.draw_rect(Rect2(x0 + 12, judge_y + 14, lane_w - 24, 42), A.GOLD if holding else A.BORDER, false, 2.0)
				_overlay.draw_string(font, Vector2(x0 + 12, judge_y + 42), _lane_names[i], HORIZONTAL_ALIGNMENT_CENTER, lane_w - 24, 20, A.BG_SHADOW if holding else A.INK)

		# 판정 팝업 텍스트
		if _judge_timer > 0.0:
			var a := clampf(_judge_timer / 0.2, 0.0, 1.0)
			_overlay.draw_string(font, Vector2(LANE_X, 340), _judge_text, HORIZONTAL_ALIGNMENT_CENTER, LANE_W, 38, Color(_judge_color, a))

	# Step 4: 승패 규칙 시각 다이어그램
	elif _step == 3:
		var box := Rect2(46, 92, 558, 578)
		_overlay.draw_rect(box, A.SURFACE)
		_overlay.draw_rect(box, A.BORDER, false, 3.0)

		_overlay.draw_string(font, Vector2(72, 142), "■ 배틀 HUD 한눈에 보기", HORIZONTAL_ALIGNMENT_LEFT, 500, 24, A.GOLD)

		# 적 HP 카드
		_overlay.draw_rect(Rect2(72, 168, 506, 150), A.BASE)
		_overlay.draw_rect(Rect2(72, 168, 506, 150), A.RED, false, 2.0)
		_overlay.draw_string(font, Vector2(92, 202), "상대 HP  (목표 정확도까지 남은 거리)", HORIZONTAL_ALIGNMENT_LEFT, 470, 19, A.RED)
		var demo_ratio := 0.5 - 0.5 * cos(_clock * 1.6)
		var bar_rect := Rect2(92, 222, 466, 22)
		_overlay.draw_rect(bar_rect, A.BG_SHADOW)
		_overlay.draw_rect(Rect2(92, 222, 466 * (1.0 - demo_ratio), 22), A.RED)
		var status_txt := "목표 정확도 달성 → 적 HP 0% 격파 (승리!)" if demo_ratio > 0.82 else "곡 끝날 때 목표 정확도 이상이면 0% 격파!"
		_overlay.draw_string(font, Vector2(92, 276), status_txt, HORIZONTAL_ALIGNMENT_LEFT, 470, 17, A.GOLD if demo_ratio > 0.82 else A.INK)
		_overlay.draw_string(font, Vector2(92, 302), "예) 목표 70% 곡 → 최종 정확도 70.00% 이상이면 승리", HORIZONTAL_ALIGNMENT_LEFT, 470, 15, A.INK_MUTED)

		# 내 HP 카드
		_overlay.draw_rect(Rect2(72, 342, 506, 150), A.BASE)
		_overlay.draw_rect(Rect2(72, 342, 506, 150), A.MINT, false, 2.0)
		_overlay.draw_string(font, Vector2(92, 376), "내 HP  (생존 게이지 — 기본 100)", HORIZONTAL_ALIGNMENT_LEFT, 470, 19, A.MINT)
		var hp_ratio := clampf(1.0 - fmod(_clock * 0.22, 1.0), 0.08, 1.0)
		_overlay.draw_rect(Rect2(92, 396, 466, 22), A.BG_SHADOW)
		_overlay.draw_rect(Rect2(92, 396, 466 * hp_ratio, 22), A.RED if hp_ratio < 0.3 else A.MINT)
		_overlay.draw_string(font, Vector2(92, 450), "노트를 MISS할 때마다 감소 → 0이 되면 즉시 폭사!", HORIZONTAL_ALIGNMENT_LEFT, 470, 17, A.INK)
		_overlay.draw_string(font, Vector2(92, 476), "정확도가 높아도 내 HP가 0이 되면 바로 패배해요.", HORIZONTAL_ALIGNMENT_LEFT, 470, 15, A.INK_MUTED)

		# RUSH 카드
		_overlay.draw_rect(Rect2(72, 516, 506, 126), A.BASE)
		_overlay.draw_rect(Rect2(72, 516, 506, 126), A.GOLD, false, 2.0)
		_overlay.draw_string(font, Vector2(92, 550), "RUSH 게이지  (x1 → 최대 x5)", HORIZONTAL_ALIGNMENT_LEFT, 470, 19, A.GOLD)
		_overlay.draw_string(font, Vector2(92, 586), "콤보를 이으면 화력이 점점 올라가고,", HORIZONTAL_ALIGNMENT_LEFT, 470, 16, A.INK)
		_overlay.draw_string(font, Vector2(92, 612), "MISS가 나면 x1로 초기화돼요.", HORIZONTAL_ALIGNMENT_LEFT, 470, 16, A.INK_MUTED)

	# Step 5: 기믹 예고 & 플레이테스트 안내 미리보기
	elif _step == 4:
		var box := Rect2(46, 92, 558, 578)
		_overlay.draw_rect(box, A.SURFACE)
		_overlay.draw_rect(box, A.BORDER, false, 3.0)

		_overlay.draw_string(font, Vector2(72, 142), "■ 보스 기믹 경고 미리보기", HORIZONTAL_ALIGNMENT_LEFT, 500, 23, A.GOLD)
		var pulse := 0.55 + 0.45 * sin(_clock * 6.5)
		var banner_rect := Rect2(72, 168, 506, 58)
		_overlay.draw_rect(banner_rect, Color(0.11, 0.05, 0.16, 0.96))
		_overlay.draw_rect(banner_rect, Color(A.GOLD, pulse), false, 3.0)
		var sec_left := 5 - int(fmod(_clock, 3.0))
		_overlay.draw_string(font, Vector2(82, 205), "⚠ 기믹 예고 (%d초 후) — 워밍업 가속 (배속 x1.12)" % sec_left, HORIZONTAL_ALIGNMENT_CENTER, 486, 18, A.GOLD)

		_overlay.draw_string(font, Vector2(72, 260), "발동 3~5초 전에 배너와 경고음으로 미리 예고돼요.", HORIZONTAL_ALIGNMENT_LEFT, 500, 17, A.INK)
		_overlay.draw_string(font, Vector2(72, 288), "(참고: 후반 Reta 티어 이상은 기믹 없는 순수 승부!)", HORIZONTAL_ALIGNMENT_LEFT, 500, 16, A.INK_MUTED)

		# 플레이테스트 자동 설정 카드
		_overlay.draw_rect(Rect2(72, 340, 506, 294), A.BASE)
		_overlay.draw_rect(Rect2(72, 340, 506, 294), A.MINT, false, 2.0)
		_overlay.draw_string(font, Vector2(92, 380), "■ 플레이테스트 자동 설정", HORIZONTAL_ALIGNMENT_LEFT, 470, 22, A.MINT)
		_overlay.draw_string(font, Vector2(92, 418), "20초 테스트 곡만 한 판 치면 자동으로 추천해 줘요:", HORIZONTAL_ALIGNMENT_LEFT, 470, 17, A.INK)
		_overlay.draw_string(font, Vector2(104, 456), "• 오디오 싱크 오프셋 (ms)", HORIZONTAL_ALIGNMENT_LEFT, 450, 17, A.GOLD)
		_overlay.draw_string(font, Vector2(104, 488), "• 내 손 반응에 맞춘 DJMAX 배속", HORIZONTAL_ALIGNMENT_LEFT, 450, 17, A.GOLD)
		_overlay.draw_string(font, Vector2(104, 520), "• 오디오 버퍼 32 samples", HORIZONTAL_ALIGNMENT_LEFT, 450, 17, A.GOLD)
		_overlay.draw_string(font, Vector2(92, 568), "위치: [X] 메뉴 → 설정, 또는 사돌 마을 조율 단말기", HORIZONTAL_ALIGNMENT_LEFT, 470, 16, A.INK_MUTED)
		_overlay.draw_string(font, Vector2(92, 602), "지금 바로 오른쪽 메뉴에서 실행해 볼 수도 있어요!", HORIZONTAL_ALIGNMENT_LEFT, 470, 16, A.MINT)


func _x_is_lane_key() -> bool:
	for c in _lane_codes:
		if c == KEY_X:
			return true
	return false


func _all_keys_checked() -> bool:
	for v in _key_checked:
		if not v:
			return false
	return true


func _exit_tutorial() -> void:
	if _closing:
		return
	_closing = true
	_playfield.stop()
	Game.play_sfx("cancel", -3.0)
	closed.emit()


func _activate_finish_choice() -> void:
	if _busy_child or _closing:
		return
	var sel := _finish_list.get_selected_items()
	var idx: int = sel[0] if not sel.is_empty() else 0
	match idx:
		0:
			Game.play_sfx("confirm", -3.0)
			_closing = true
			_playfield.stop()
			closed.emit()
		1:
			Game.play_sfx("confirm", -3.0)
			_busy_child = true
			var pt := PLAYTEST_SCENE.instantiate()
			add_child(pt)
			if pt is CanvasLayer:
				Ui.push_layer(pt, 50)
			await pt.closed
			pt.queue_free()
			_busy_child = false
			_closing = true
			closed.emit()
		_:
			Game.play_sfx("confirm", -3.0)
			_enter_step(0)


func _input(event: InputEvent) -> void:
	if _busy_child or _closing or event.is_echo():
		return
	if not (event is InputEventKey) or not event.pressed:
		return
	var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode

	# ESC는 어느 단계에서나 즉시 안전하게 종료
	if code == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_exit_tutorial()
		return

	# 실시간 연주 중(Step 2/3 PLAY)에는 레인 키를 RhythmPlayfield로 그대로 넘기고 배속/ESC만 처리
	if _sub == SubPhase.PLAY:
		if code == KEY_1 or code == KEY_MINUS:
			GameState.step_scroll_speed(-1)
			_speed_dirty = true
			_playfield.scroll_speed = GameState.scroll_speed
			_refresh_play_live(STEP2_GOAL if _step == 1 else STEP3_GOAL)
			_hint_lbl.text = "[1/2] 배속 조절 (%.1f)   |   [ESC] 튜토리얼 나가기" % GameState.display_speed()
			get_viewport().set_input_as_handled()
		elif code == KEY_2 or code == KEY_EQUAL:
			GameState.step_scroll_speed(1)
			_speed_dirty = true
			_playfield.scroll_speed = GameState.scroll_speed
			_refresh_play_live(STEP2_GOAL if _step == 1 else STEP3_GOAL)
			_hint_lbl.text = "[1/2] 배속 조절 (%.1f)   |   [ESC] 튜토리얼 나가기" % GameState.display_speed()
			get_viewport().set_input_as_handled()
		return

	# Step 1: 4K 키 직접 눌러서 확인
	if _step == 0:
		var matched_lane := -1
		for i in mini(4, _lane_codes.size()):
			if code == _lane_codes[i] or event.keycode == _lane_codes[i]:
				matched_lane = i
				break
		if matched_lane >= 0:
			_key_checked[matched_lane] = true
			_key_flash[matched_lane] = 0.35
			Game.play_sfx("hit_perfect", -4.0)
			_refresh_step1_live()
			if _all_keys_checked() and _advance_in <= 0.0:
				_advance_in = 0.55
			_overlay.queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if not _x_is_lane_key() and event.is_action_pressed("cancel"):
			get_viewport().set_input_as_handled()
			_exit_tutorial()
			return
		if code == KEY_ENTER or code == KEY_KP_ENTER or (_all_keys_checked() and event.is_action_pressed("interact")):
			get_viewport().set_input_as_handled()
			Game.play_sfx("confirm", -3.0)
			_enter_step(1)
		return

	# Step 2 / Step 3: BRIEF / RESULT
	if _step in [1, 2]:
		if event.is_action_pressed("cancel"):
			get_viewport().set_input_as_handled()
			_exit_tutorial()
			return
		if code == KEY_1 or code == KEY_MINUS:
			GameState.step_scroll_speed(-1)
			_speed_dirty = true
			_playfield.scroll_speed = GameState.scroll_speed
			if _sub == SubPhase.BRIEF:
				_enter_step(_step)
			get_viewport().set_input_as_handled()
			return
		if code == KEY_2 or code == KEY_EQUAL:
			GameState.step_scroll_speed(1)
			_speed_dirty = true
			_playfield.scroll_speed = GameState.scroll_speed
			if _sub == SubPhase.BRIEF:
				_enter_step(_step)
			get_viewport().set_input_as_handled()
			return
		if _sub == SubPhase.BRIEF:
			if event.is_action_pressed("interact"):
				get_viewport().set_input_as_handled()
				Game.play_sfx("confirm", -3.0)
				_start_practice()
		elif _sub == SubPhase.RESULT:
			if code == KEY_R:
				get_viewport().set_input_as_handled()
				Game.play_sfx("confirm", -3.0)
				_start_practice()
			elif code == KEY_N:
				get_viewport().set_input_as_handled()
				Game.play_sfx("confirm", -3.0)
				_enter_step(_step + 1)
			elif event.is_action_pressed("interact"):
				get_viewport().set_input_as_handled()
				Game.play_sfx("confirm", -3.0)
				if _hits >= (STEP2_GOAL if _step == 1 else STEP3_GOAL):
					_enter_step(_step + 1)
				else:
					_start_practice()
		return

	# Step 4: 승패 규칙
	if _step == 3:
		if event.is_action_pressed("cancel"):
			get_viewport().set_input_as_handled()
			_exit_tutorial()
		elif event.is_action_pressed("interact"):
			get_viewport().set_input_as_handled()
			Game.play_sfx("confirm", -3.0)
			_enter_step(4)
		return

	# Step 5: 완료 선택지
	if _step == 4:
		if event.is_action_pressed("cancel"):
			get_viewport().set_input_as_handled()
			_exit_tutorial()
		elif event.is_action_pressed("interact"):
			get_viewport().set_input_as_handled()
			_activate_finish_choice()
