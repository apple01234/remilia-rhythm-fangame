extends CanvasLayer
## 리듬게임 통합 설정 (DJMAX Respect V / EZ2ON Reboot:R 필수 옵션 반영)
## 오디오 드라이버(ASIO/WASAPI), DSP 버퍼, 오디오·시각 싱크, 노트 속도, BGA Dim, 레인 커버(SUDDEN+),
## 판정선 높이, FAST/SLOW, 판정 오차 바, 4K 키 프리셋, 타건음·마스터 볼륨.

signal closed

const CALIBRATION := preload("res://scenes/calibration/calibration.tscn")

const DESCRIPTIONS := [
	"FMOD 오디오 출력 드라이버. ASIO 장치가 없으면 자동으로 WASAPI/기본 출력으로 전환됩니다.",
	"FMOD DSP 버퍼 길이(샘플). 낮을수록 입력 지연이 줄어듭니다. (64~128 권장, 끊기면 256)",
	"실제 소리에 맞춰 오디오 싱크 보정(ms)을 측정합니다. [Z]로 측정 화면을 엽니다.",
	"노트 표시 위치만 미세 조정합니다. (+면 노트가 늦게 보이고, -면 빠르게 보입니다)",
	"노트 낙하 속도. 전투 중에도 [1]/[2] 또는 [F3]/[F4] 키로 실시간 조절할 수 있습니다.",
	"4K 기본 키 배치를 선택합니다. (D F J K / A S ; ' / Z X . /)",
	"전투 배경(BGA)을 어둡게 눌러 노트 시인성을 높입니다. (0% ~ 95%)",
	"레인 상단을 가리는 SUDDEN+ 커버입니다. 시선 고정에 유용합니다. (0% ~ 50%)",
	"판정선의 세로 위치를 조절합니다. (-60px ~ +40px)",
	"PERFECT 외 판정 시 FAST(빠름) / SLOW(느림) 방향을 함께 표시합니다.",
	"판정선 아래에 실시간 타이밍 오차 바(Hit Error Bar)를 표시합니다.",
	"마스터 오디오 볼륨을 조절합니다.",
	"노트 타격 효과음(키음) 볼륨을 조절합니다.",
	"표준은 밝은 곳에 빛이 번지고, 아케이드 CRT는 옛 오락실 모니터처럼 보입니다. 화면이 끊기면 끄세요.",
	"치지직 등 시청자 참여 응원 투표 설정을 엽니다.",
	"설정을 저장하고 이전 화면으로 돌아갑니다.",
]

var _list: ItemList
var _desc: Label
var _busy := false
var _ready_done := false


func _ready() -> void:
	Ui.push_layer(self, 24)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.03, 0.07, 0.76)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var v := Ui.make_panel(self, Rect2(200, 56, 880, 608), "리듬게임 설정")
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
		["interact", "실행", "Z"],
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
	_ready_done = true


func _update_desc(idx: int) -> void:
	if idx >= 0 and idx < DESCRIPTIONS.size():
		_desc.text = DESCRIPTIONS[idx]


func _refresh() -> void:
	var sel := _list.get_selected_items()
	var idx := sel[0] if not sel.is_empty() else 0
	_list.clear()
	_list.add_item("오디오 출력 드라이버   ◀ %s ▶" % GameState.AUDIO_MODES[GameState.audio_output_mode])
	_list.add_item("DSP 버퍼 크기   ◀ %d samples ▶" % GameState.dsp_buffer_size)
	_list.add_item("오디오 싱크 보정   (현재 %+d ms)  [Z 측정]" % roundi(GameState.audio_offset_ms))
	_list.add_item("시각 판정 오프셋   ◀ %+d ms ▶" % roundi(GameState.visual_offset_ms))
	_list.add_item("노트 속도 (SPEED)   ◀ %.1f ▶" % (GameState.scroll_speed / 0.9 * 5.0))
	_list.add_item("4K 키 배치 프리셋   ◀ %s ▶" % GameState.KEY_PRESET_NAMES[GameState.key_preset])
	_list.add_item("배경 어둡기 (BGA DIM)   ◀ %d%% ▶" % roundi(GameState.bga_dim * 100.0))
	_list.add_item("레인 커버 (SUDDEN+)   ◀ %d%% ▶" % roundi(GameState.lane_cover * 100.0))
	_list.add_item("판정선 높이   ◀ %+d px ▶" % roundi(GameState.judge_line_offset))
	_list.add_item("FAST / SLOW 표시   ◀ %s ▶" % ("ON" if GameState.show_fast_slow else "OFF"))
	_list.add_item("판정 오차 바 (Hit Error)   ◀ %s ▶" % ("ON" if GameState.show_hit_error else "OFF"))
	_list.add_item("마스터 볼륨   ◀ %d%% ▶" % roundi(GameState.volume * 100.0))
	_list.add_item("타건음(키음) 볼륨   ◀ %d%% ▶" % roundi(GameState.keysound_volume * 100.0))
	_list.add_item("화면 효과   ◀ %s ▶" % GameState.POST_FX_MODES[GameState.post_fx_mode])
	_list.add_item("시청자 참여 설정   [Z 열기]")
	_list.add_item("닫기")
	idx = clampi(idx, 0, _list.item_count - 1)
	_list.select(idx)
	_list.ensure_current_is_visible()
	_update_desc(idx)


func _input(event: InputEvent) -> void:
	if _busy or event.is_echo() and not (event.is_action("move_left") or event.is_action("move_right")):
		return
	var sel := _list.get_selected_items()
	if sel.is_empty():
		return
	var i: int = sel[0]
	if event.is_action_pressed("move_left") or event.is_action_pressed("move_right"):
		var dir := 1 if event.is_action_pressed("move_right") else -1
		var changed := true
		match i:
			0:
				GameState.audio_output_mode = posmod(GameState.audio_output_mode + dir, GameState.AUDIO_MODES.size())
			1:
				var bi := GameState.DSP_BUFFERS.find(GameState.dsp_buffer_size)
				bi = clampi((bi if bi >= 0 else 2) + dir, 0, GameState.DSP_BUFFERS.size() - 1)
				GameState.dsp_buffer_size = GameState.DSP_BUFFERS[bi]
			2:
				GameState.audio_offset_ms = clampf(GameState.audio_offset_ms + dir * 5.0, -250.0, 250.0)
			3:
				GameState.visual_offset_ms = clampf(GameState.visual_offset_ms + dir * 5.0, -100.0, 100.0)
			4:
				GameState.scroll_speed = clampf(GameState.scroll_speed + dir * 0.09, 0.36, 2.7)
			5:
				GameState.key_preset = posmod(GameState.key_preset + dir, GameState.KEY_PRESET_NAMES.size())
			6:
				GameState.bga_dim = clampf(GameState.bga_dim + dir * 0.05, 0.0, 0.95)
			7:
				GameState.lane_cover = clampf(GameState.lane_cover + dir * 0.05, 0.0, 0.50)
			8:
				GameState.judge_line_offset = clampf(GameState.judge_line_offset + dir * 10.0, -60.0, 40.0)
			9:
				GameState.show_fast_slow = not GameState.show_fast_slow
			10:
				GameState.show_hit_error = not GameState.show_hit_error
			11:
				GameState.volume = clampf(GameState.volume + dir * 0.05, 0.0, 1.0)
			12:
				GameState.keysound_volume = clampf(GameState.keysound_volume + dir * 0.05, 0.0, 1.0)
			13:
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
		if i == 2 or i == 14:
			Game.play_sfx("confirm", -3.0)
			_busy = true
			var screen := CALIBRATION if i == 2 else preload("res://scenes/audience/audience.tscn")
			var c := screen.instantiate()
			add_child(c)
			if c is CanvasLayer:
				Ui.push_layer(c)
			await c.closed
			c.queue_free()
			_busy = false
			_refresh()
			_list.grab_focus()
		elif i == 9 or i == 10:
			Game.play_sfx("cursor", -4.0)
			if i == 9:
				GameState.show_fast_slow = not GameState.show_fast_slow
			else:
				GameState.show_hit_error = not GameState.show_hit_error
			GameState.save_settings()
			_refresh()
		elif i == 13:
			Game.play_sfx("cursor", -4.0)
			GameState.post_fx_mode = posmod(GameState.post_fx_mode + 1, GameState.POST_FX_MODES.size())
			GameState.save_settings()
			_refresh()
		elif i == 15:
			Game.play_sfx("cancel", -3.0)
			closed.emit()
	elif event.is_action_pressed("cancel"):
		get_viewport().set_input_as_handled()
		Game.play_sfx("cancel", -3.0)
		closed.emit()
