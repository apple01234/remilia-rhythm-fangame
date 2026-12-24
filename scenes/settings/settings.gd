extends CanvasLayer
## 리듬게임 설정: 오디오 출력, 오디오 버퍼(32~512), 싱크 보정, 1칸 단위 배속,
## 원하는 키 직접 지정 4K 키배치, BGA 어둡기, 레인 커버, 판정선 높이, 화면 효과.

signal closed

const CALIBRATION := preload("res://scenes/calibration/calibration.tscn")

const DESCRIPTIONS := [
	"소리 출력 방식이에요. ASIO 장치가 없으면 자동으로 WASAPI나 기본 출력으로 넘어갑니다.",
	"오디오 버퍼 크기예요. 낮출수록 입력 지연이 줄어듭니다. (32~128 추천, 소리가 끊기면 256)",
	"최대 주사율(FPS)을 설정합니다. (기본 240 FPS, 60은 수직 동기화 사용)",
	"메트로놈 박자에 맞춰 눌러 오디오 싱크(ms)를 맞춥니다. [Z]로 측정 화면을 열어요.",
	"노트가 보이는 위치만 미세하게 맞춥니다. (+면 노트가 늦게 보이고, -면 빨리 보여요)",
	"DJMAX 기준 보정 배속이에요. ←→나 플레이 중 [1]/[2] 키로 0.1(1칸)씩 조절합니다. (1.0~12.0)",
	"4K 키 배치예요. ←→로 프리셋을 고르거나, [Z]를 눌러 원하는 키 4개를 직접 지정하세요!",
	"노트 모양을 바형(BAR) 또는 써클(CIRCLE)로 바꿉니다. 어떤 색상 스킨에도 바로 적용돼요.",
	"키를 누를 때 레인 위로 올라오는 키빔 빛줄기를 켜거나 끕니다.",
	"플레이 배경(BGA)을 어둡게 눌러 노트가 더 잘 보이게 합니다. (0% ~ 95%)",
	"레인 위쪽을 가리는 SUDDEN+ 커버예요. 시선 고정할 때 유용합니다. (0% ~ 50%)",
	"판정선 세로 위치를 위아래로 맞춥니다. (-60px ~ +40px)",
	"콤보 숫자가 표시되는 세로 위치를 조정합니다. (-120px ~ +200px)",
	"정확도(%) 판정 글씨가 표시되는 세로 위치를 조정합니다. (-200px ~ +140px)",
	"바형 FAST/SLOW 타이밍 인디케이터의 세로 위치를 조정합니다. (-260px ~ +60px)",
	"텍스트 패슬 가이드를 대체하는 바형 FAST/SLOW 판정 인디케이터를 켜거나 끕니다.",
	"전체 음량을 조절합니다.",
	"노트 칠 때 나는 타격음 볼륨을 조절합니다.",
	"표준은 조명·빛 번짐이 켜지고, 아케이드 CRT는 옛 오락실 화면처럼 보입니다. 버벅이면 끄세요.",
	"치지직 후원 연동 및 패널티 리허설 설정을 엽니다.",
	"설정을 저장하고 이전 화면으로 돌아갑니다.",
]

var _list: ItemList
var _desc: Label
var _busy := false
var _ready_done := false
var _rebinding := false
var _rebind_keys: PackedInt32Array = PackedInt32Array()


func _ready() -> void:
	Ui.push_layer(self, 24)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.03, 0.07, 0.76)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var v := Ui.make_panel(self, Rect2(180, 40, 920, 640), "게임 설정")
	_list = Ui.item_list([])
	v.add_child(_list)
	_desc = Ui.label("", 17, ArcadeTheme.GOLD)
	_desc.custom_minimum_size = Vector2(0, 46)
	v.add_child(_desc)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	footer.add_child(Ui.hint_bar([
		[["move_up", "move_down"], "항목", "↑↓"],
		[["move_left", "move_right"], "변경", "←→"],
		["interact", "실행/키지정", "Z"],
		["cancel", "닫기", "X"],
	], 15, ArcadeTheme.INK_MUTED))
	var plug_lbl := Ui.label(PluginBridge.active_plugin_summary(), 13, ArcadeTheme.INK_MUTED)
	plug_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plug_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	plug_lbl.clip_text = true
	plug_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	footer.add_child(plug_lbl)
	v.add_child(footer)
	_list.item_selected.connect(func(idx):
		if _ready_done:
			Game.play_sfx("cursor", -4.0)
		_update_desc(idx)
	)
	_refresh()
	_list.grab_focus()
	_list.get_v_scroll_bar().set_deferred("value", 0.0)
	_ready_done = true


func _update_desc(idx: int) -> void:
	if _rebinding:
		var chosen := PackedStringArray()
		for c in _rebind_keys:
			chosen.append("[%s]" % GameState.key_short_name(c))
		var cur_txt := " ".join(chosen) if not chosen.is_empty() else "없음"
		_desc.text = "%d번 레인 키를 누르세요!  (지정됨: %s  /  [ESC] 취소)" % [_rebind_keys.size() + 1, cur_txt]
		return
	if idx >= 0 and idx < DESCRIPTIONS.size():
		_desc.text = DESCRIPTIONS[idx]


func _key_preset_label() -> String:
	if GameState.key_preset == GameState.KEY_PRESET_CUSTOM:
		return "직접 (%s)" % GameState.active_4k_display()
	return GameState.KEY_PRESET_NAMES[GameState.key_preset]


func _fps_label() -> String:
	return "무제한" if GameState.max_fps == 0 else "%d FPS" % GameState.max_fps


func _refresh() -> void:
	var sel := _list.get_selected_items()
	var idx := sel[0] if not sel.is_empty() else 0
	_list.clear()
	_list.add_item("오디오 출력 방식   ◀ %s ▶" % GameState.AUDIO_MODES[GameState.audio_output_mode])
	_list.add_item("오디오 버퍼 크기   ◀ %d samples ▶" % GameState.dsp_buffer_size)
	_list.add_item("최대 주사율 (FPS)   ◀ %s ▶" % _fps_label())
	_list.add_item("오디오 싱크 보정   (현재 %+d ms)  [Z 측정]" % roundi(GameState.audio_offset_ms))
	_list.add_item("시각 판정 오프셋   ◀ %+d ms ▶" % roundi(GameState.visual_offset_ms))
	_list.add_item("노트 배속 (SPEED)   ◀ %.1f ▶" % GameState.display_speed())
	_list.add_item("4K 키 배치   ◀ %s ▶  [Z 직접 지정]" % _key_preset_label())
	_list.add_item("노트 모양   ◀ %s ▶" % GameState.NOTE_SHAPES[GameState.note_shape])
	_list.add_item("키빔 표시   ◀ %s ▶" % ("ON" if GameState.key_beam else "OFF"))
	_list.add_item("배경 어둡기 (BGA DIM)   ◀ %d%% ▶" % roundi(GameState.bga_dim * 100.0))
	_list.add_item("레인 커버 (SUDDEN+)   ◀ %d%% ▶" % roundi(GameState.lane_cover * 100.0))
	_list.add_item("판정선 높이   ◀ %+d px ▶" % roundi(GameState.judge_line_offset))
	_list.add_item("콤보 표시 위치   ◀ %+d px ▶" % roundi(GameState.combo_y_offset))
	_list.add_item("판정 표시 위치   ◀ %+d px ▶" % roundi(GameState.judge_y_offset))
	_list.add_item("인디케이터 위치   ◀ %+d px ▶" % roundi(GameState.indicator_y_offset))
	_list.add_item("바형 판정 인디케이터   ◀ %s ▶" % ("ON" if GameState.show_hit_error else "OFF"))
	_list.add_item("전체 음량   ◀ %d%% ▶" % roundi(GameState.volume * 100.0))
	_list.add_item("타격음 볼륨   ◀ %d%% ▶" % roundi(GameState.keysound_volume * 100.0))
	_list.add_item("화면 효과   ◀ %s ▶" % GameState.POST_FX_MODES[GameState.post_fx_mode])
	_list.add_item("시청자 후원 설정   [Z 열기]")
	_list.add_item("닫기")
	idx = clampi(idx, 0, _list.item_count - 1)
	_list.select(idx)
	_list.ensure_current_is_visible()
	_update_desc(idx)


func _handle_rebind_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if code == KEY_ESCAPE:
		_rebinding = false
		_rebind_keys.clear()
		Game.play_sfx("cancel", -3.0)
		_refresh()
		return
	if code == KEY_NONE or code == KEY_UNKNOWN:
		return
	if code in _rebind_keys:
		Game.play_sfx("cancel", -4.0)
		_desc.text = "[%s] 키는 이미 지정됐어요! 다른 키를 눌러 주세요. ([ESC] 취소)" % GameState.key_short_name(code)
		return
	_rebind_keys.append(code)
	Game.play_sfx("cursor", -3.0)
	if _rebind_keys.size() >= 4:
		_rebinding = false
		GameState.set_custom_4k_keys(_rebind_keys)
		GameState.save_settings()
		_rebind_keys.clear()
		Game.play_sfx("confirm", -2.0)
		_refresh()
		_desc.text = "4K 키 배치가 [%s]로 저장됐어요!" % GameState.active_4k_display()
	else:
		_update_desc(6)


func _input(event: InputEvent) -> void:
	if _busy:
		return
	if _rebinding:
		_handle_rebind_input(event)
		return
	var sel := _list.get_selected_items()
	if sel.is_empty():
		return
	var i: int = sel[0]
	# 배속(5번)은 키를 꾹 눌러도 한 번에 1칸씩만 깔끔하게 움직이도록 echo 차단
	if event.is_echo() and (i == 5 or not (event.is_action("move_left") or event.is_action("move_right"))):
		return
	if event.is_action_pressed("move_left") or event.is_action_pressed("move_right"):
		var dir := 1 if event.is_action_pressed("move_right") else -1
		var changed := true
		match i:
			0:
				GameState.audio_output_mode = posmod(GameState.audio_output_mode + dir, GameState.AUDIO_MODES.size())
			1:
				var bi := GameState.DSP_BUFFERS.find(GameState.dsp_buffer_size)
				bi = clampi((bi if bi >= 0 else 3) + dir, 0, GameState.DSP_BUFFERS.size() - 1)
				GameState.dsp_buffer_size = GameState.DSP_BUFFERS[bi]
			2:
				var fi := GameState.FPS_LIMITS.find(GameState.max_fps)
				fi = posmod((fi if fi >= 0 else 4) + dir, GameState.FPS_LIMITS.size())
				GameState.max_fps = GameState.FPS_LIMITS[fi]
			3:
				GameState.audio_offset_ms = clampf(GameState.audio_offset_ms + dir * 5.0, -250.0, 250.0)
			4:
				GameState.visual_offset_ms = clampf(GameState.visual_offset_ms + dir * 5.0, -100.0, 100.0)
			5:
				GameState.step_scroll_speed(dir)
			6:
				GameState.key_preset = posmod(GameState.key_preset + dir, GameState.KEY_PRESET_NAMES.size())
			7:
				GameState.note_shape = posmod(GameState.note_shape + dir, GameState.NOTE_SHAPES.size())
			8:
				GameState.key_beam = not GameState.key_beam
			9:
				GameState.bga_dim = clampf(GameState.bga_dim + dir * 0.05, 0.0, 0.95)
			10:
				GameState.lane_cover = clampf(GameState.lane_cover + dir * 0.05, 0.0, 0.50)
			11:
				GameState.judge_line_offset = clampf(GameState.judge_line_offset + dir * 10.0, -60.0, 40.0)
			12:
				GameState.combo_y_offset = clampf(GameState.combo_y_offset + dir * 10.0, -120.0, 200.0)
			13:
				GameState.judge_y_offset = clampf(GameState.judge_y_offset + dir * 10.0, -200.0, 140.0)
			14:
				GameState.indicator_y_offset = clampf(GameState.indicator_y_offset + dir * 10.0, -260.0, 60.0)
			15:
				GameState.show_hit_error = not GameState.show_hit_error
			16:
				GameState.volume = clampf(GameState.volume + dir * 0.05, 0.0, 1.0)
			17:
				GameState.keysound_volume = clampf(GameState.keysound_volume + dir * 0.05, 0.0, 1.0)
			18:
				GameState.post_fx_mode = posmod(GameState.post_fx_mode + dir, GameState.POST_FX_MODES.size())
			_:
				changed = false
		if changed:
			Game.play_sfx("cursor", -4.0)
			GameState.save_settings()
			_refresh()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		if i == 6:
			Game.play_sfx("confirm", -3.0)
			_rebinding = true
			_rebind_keys = PackedInt32Array()
			_update_desc(6)
			return
		if i == 3 or i == 19:
			Game.play_sfx("confirm", -3.0)
			_busy = true
			var screen := CALIBRATION if i == 3 else preload("res://scenes/audience/audience.tscn")
			var c := screen.instantiate()
			add_child(c)
			if c is CanvasLayer:
				Ui.push_layer(c)
			await c.closed
			c.queue_free()
			_busy = false
			_refresh()
			_list.grab_focus()
		elif i == 7 or i == 8 or i == 15 or i == 18:
			Game.play_sfx("cursor", -4.0)
			match i:
				7: GameState.note_shape = posmod(GameState.note_shape + 1, GameState.NOTE_SHAPES.size())
				8: GameState.key_beam = not GameState.key_beam
				15: GameState.show_hit_error = not GameState.show_hit_error
				18: GameState.post_fx_mode = posmod(GameState.post_fx_mode + 1, GameState.POST_FX_MODES.size())
			GameState.save_settings()
			_refresh()
		elif i == 20:
			Game.play_sfx("cancel", -3.0)
			closed.emit()
	elif event.is_action_pressed("cancel"):
		get_viewport().set_input_as_handled()
		Game.play_sfx("cancel", -3.0)
		closed.emit()
