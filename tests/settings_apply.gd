extends Node
## 설정 화면에서 키 배치와 화면 효과를 바꾸면 필드, 퍼즐, 미니게임, 싱크 보정에 바로 반영되는지 본다.
## 실행: godot --headless --path . res://tests/settings_apply.tscn

const SETTINGS := preload("res://scenes/settings/settings.tscn")
const METRONOME := preload("res://scenes/minigame/metronome.tscn")
const CALIBRATION := preload("res://scenes/calibration/calibration.tscn")
const SettingsScript := preload("res://scenes/settings/settings.gd")
const KEY_ROW := SettingsScript.ROW_KEY_BIND
const FX_ROW := SettingsScript.ROW_POST_FX
const AUTO_ROW := SettingsScript.ROW_AUTO_PLAY

var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func press(code: int) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		Input.parse_input_event(event)
	Input.flush_buffered_events()
	await get_tree().process_frame


func go(id: String, to: Variant) -> void:
	Game.busy = true
	await Game.change_map(id, to)
	Game.busy = false


## 설정 화면을 열고 한 항목의 값을 오른쪽 방향키로 바꾼다
func change_setting(row: int) -> void:
	var s := SETTINGS.instantiate()
	add_child(s)
	await get_tree().process_frame
	s._list.select(row)
	await press(KEY_RIGHT)
	s.queue_free()
	await get_tree().process_frame


func stone_labels() -> String:
	var labels := ""
	for stone in Game.field.script_obj._stones:
		labels += stone.data["label"]
	return labels


func post_fx_node() -> Node:
	for child in Game.field.get_children():
		if not child.is_queued_for_deletion() and (child is PostFx or child.name == "LitPostProcessAuto"):
			return child
	return null


func lit_lighting_node() -> Node:
	var n := Game.field.get_node_or_null("LitLighting")
	return n if n != null and not n.is_queued_for_deletion() else null


func liquid_water_node() -> Node:
	var n := Game.field.get_node_or_null("LiquidWaterLayer")
	return n if n != null and not n.is_queued_for_deletion() else null


func _ready() -> void:
	await get_tree().process_frame
	get_tree().current_scene = null
	Dialogue.auto_advance = true
	var saved := [GameState.key_preset, GameState.post_fx_mode, GameState.audio_offset_ms]
	GameState.reset()
	GameState.key_preset = 0
	GameState.post_fx_mode = 0

	await go("lake_reeds", "<")
	var saved_auto := GameState.auto_play
	await change_setting(AUTO_ROW)
	GameState.auto_play = saved_auto
	GameState.load_settings()
	check(GameState.auto_play != saved_auto, "AUTO 모드: 방향키로 변경 후 설정 저장 및 복원")
	await change_setting(AUTO_ROW)
	check(GameState.auto_play == saved_auto, "AUTO 모드: 다시 전환")
	check(stone_labels() == "DFJK", "갈대 늪 돌에 기본 키가 적혀 있다")
	await change_setting(KEY_ROW)
	check(stone_labels() == "AS;'", "설정을 바꾸면 돌에 적힌 키가 바로 바뀐다")
	await change_setting(KEY_ROW)
	check(stone_labels() == "ZX./", "세 번째 배치도 바로 바뀐다")
	var reeds: MapScript = Game.field.script_obj
	check(GameState.key_text(reeds._melody_names()) == "[Z] [.] [X] [/] [X] [.]", "악보도 같은 키로 적힌다")
	for lane in [0, 1]:
		await reeds.step_stone(lane)
	check(reeds._progress == 0, "틀린 돌을 밟으면 처음부터")
	for lane in reeds.MELODY:
		await reeds.step_stone(lane)
	check(GameState.flag("reeds_gate"), "바꾼 배치로 수문이 열린다")

	var m := METRONOME.instantiate()
	add_child(m)
	var closed := [false]
	m.closed.connect(func(_r): closed[0] = true)
	for code in [KEY_Z, KEY_X, KEY_PERIOD, KEY_SLASH]:
		await press(code)
	check(m._times.size() == 4 and not closed[0], "메트로놈: X도 박자로 받고 닫히지 않는다")
	for i in 14:
		await press(KEY_Z)
	check(m._done and not closed[0], "메트로놈: 한 번 더 눌러도 결과가 남는다")
	m.queue_free()
	m = METRONOME.instantiate()
	add_child(m)
	m.closed.connect(func(_r): closed[0] = true)
	await press(KEY_ESCAPE)
	check(closed[0], "메트로놈: ESC로 그만둔다")
	m.queue_free()

	var c := CALIBRATION.instantiate()
	add_child(c)
	closed[0] = false
	c.closed.connect(func(): closed[0] = true)
	await press(KEY_X)
	check(not closed[0] and c._body.text.contains("Z X . /") and c._body.text.contains("[ESC]"), "싱크 보정: 안내와 입력이 배치를 따른다")
	await press(KEY_ESCAPE)
	check(closed[0], "싱크 보정: ESC로 취소한다")
	c.queue_free()
	await get_tree().process_frame

	check(post_fx_node() != null and not ScreenFx.visible, "화면 효과: 표준")
	if PluginBridge.has_lit_lighting():
		check(lit_lighting_node() != null, "Lit 2D 조명: 표준 모드 활성")
	if PluginBridge.has_liquid():
		check(liquid_water_node() != null, "Liquid2D 수면: 갈대 늪 물가 활성")
	await change_setting(FX_ROW)
	check(post_fx_node() != null and ScreenFx.visible, "화면 효과: 아케이드 CRT가 바로 켜진다")
	await change_setting(FX_ROW)
	check(post_fx_node() == null and not ScreenFx.visible, "화면 효과: 끄기가 바로 적용된다")
	if PluginBridge.has_lit_lighting():
		check(lit_lighting_node() == null, "Lit 2D 조명: 끄기 시 비활성화")
	await change_setting(FX_ROW)
	check(post_fx_node() != null and not ScreenFx.visible, "화면 효과: 다시 표준")

	if PluginBridge.has_controller_icons():
		check(PluginBridge.make_input_icon_texture("interact") != null, "ControllerIcons: interact 아이콘 텍스처 생성")
	if PluginBridge.has_dialogue_manager():
		var prev_choice := Dialogue.auto_choice
		Dialogue.auto_choice = func(_q: String, opts: Array) -> int: return opts.size() - 1
		await Dialogue.play_resource("res://data/dialogues/luna_backstage.dialogue", "start")
		Dialogue.auto_choice = prev_choice
		check(not Dialogue.is_open, "DialogueManager: luna_backstage.dialogue 분기 완주")

	# 사람이 선 자리도 주변 바닥과 이어지고, 충돌 데이터는 그대로다
	await go("throne", "{")
	var field: Field = Game.field
	var boss: Vector2i = field.marks["1"][0]
	check(field.ground.get_cell_atlas_coords(boss) == Tiles.terrain_atlas("C", 14), "왕좌 카펫이 레밀리아 자리에서 끊기지 않는다")
	await go("castle_gate", "}")
	field = Game.field
	check(field.ground.get_cell_atlas_coords(field.marks["}"][0]) == Tiles.terrain_atlas("C", 5), "성문 카펫이 문까지 이어진다")
	check(field.tile_at(field.marks["}"][0]) == field.script_obj.base_tile(), "이동 판정에 쓰는 바닥은 바뀌지 않는다")

	# 배속 1칸(0.1) 증감, DJMAX 정확 공식(600/2722), 기본값(6.0, 240 FPS, 8000Hz, 1920x1080 전체화면, 타격음 50%), 신규 씬 로드 확인
	check(GameState.max_fps == 240, "기본 최대 주사율 240 FPS")
	check(GameState.polling_rate_hz == 8000, "기본 폴링 레이트 8000 Hz")
	check(GameState.resolution_index == 2 and GameState.window_mode == 0, "기본 해상도 1920x1080 전체화면")
	check(is_equal_approx(GameState.keysound_volume, 0.50), "기본 타격음 볼륨 50%")
	check(is_equal_approx(GameState.DEFAULT_DISPLAY_SPEED, 6.0) and is_equal_approx(GameState.SPEED_PX_PER_UNIT, 600.0 / 2722.0), "DJMAX 배속 정확 공식 (기본 6.0 = %.4f px/ms)" % (GameState.DEFAULT_DISPLAY_SPEED * GameState.SPEED_PX_PER_UNIT))
	GameState.scroll_speed = GameState.DEFAULT_DISPLAY_SPEED * GameState.SPEED_PX_PER_UNIT
	check(is_equal_approx(GameState.display_speed(), 6.0), "DJMAX 기본 표시 배속 6.0")
	GameState.scroll_speed = 7.1 * GameState.SPEED_PX_PER_UNIT
	check(is_equal_approx(GameState.display_speed(), 7.1), "DJMAX 배속 7.1 = %.4f px/ms" % GameState.scroll_speed)
	check(GameState.key_beam and GameState.note_shape == 0 and GameState.show_hit_error and not GameState.show_fast_slow, "키빔·바형 노트·바형 인디케이터 기본값 확인")
	var s_chk := SETTINGS.instantiate()
	add_child(s_chk)
	await get_tree().process_frame
	check(String(s_chk.DESCRIPTIONS[s_chk.ROW_KEYSOUND]).contains("(싱크 조정 시 타격음 볼륨을 0%로 해주세요!!)"), "타격음 볼륨 설명에 싱크 조정 안내 문구 포함")
	check(s_chk._list.item_count == s_chk.DESCRIPTIONS.size(), "설정 항목과 설명 개수 일치")
	s_chk._list.select(s_chk.ROW_SHOW_COMBO)
	await press(KEY_Z)
	check(not GameState.show_combo and GameState.show_judge, "콤보만 숨기기")
	s_chk._list.select(s_chk.ROW_SHOW_JUDGE)
	await press(KEY_RIGHT)
	GameState.show_combo = true
	GameState.show_judge = true
	GameState.load_settings()
	check(not GameState.show_combo and not GameState.show_judge and GameState.show_hit_error, "콤보와 판정 표시 설정을 따로 저장")
	await press(KEY_Z)
	s_chk._list.select(s_chk.ROW_SHOW_COMBO)
	await press(KEY_LEFT)
	check(GameState.show_combo and GameState.show_judge, "콤보와 판정 다시 표시")
	check(s_chk._preview != null, "설정 화면 우측 실시간 미리보기 존재")
	s_chk.queue_free()
	await get_tree().process_frame
	GameState.scroll_speed = 0.9
	var spd_before := GameState.display_speed()
	var spd_after := GameState.step_scroll_speed(1)
	check(is_equal_approx(spd_after - spd_before, 0.1), "배속 1칸(0.1) 증감: %.1f -> %.1f" % [spd_before, spd_after])
	GameState.combo_y_offset = 30.0
	GameState.judge_y_offset = -20.0
	GameState.indicator_y_offset = -40.0
	GameState.key_beam = false
	GameState.note_shape = 1
	check(GameState.combo_y_offset == 30.0 and GameState.judge_y_offset == -20.0 and GameState.indicator_y_offset == -40.0 and not GameState.key_beam and GameState.note_shape == 1, "HUD 위치·키빔·써클 노트 모양 상태 반영")
	GameState.combo_y_offset = 0.0
	GameState.judge_y_offset = 0.0
	GameState.indicator_y_offset = 0.0
	GameState.key_beam = true
	GameState.note_shape = 0
	GameState.add_skin("char_lion")
	GameState.equip_skin("char_lion", false)
	check(GameState.equipped_char_skin == "char_lion" and Skins.get_player_frame("down_0", "char_lion") != null, "캐릭터 스킨 재채색 캐시 생성")
	GameState.equip_skin("char_default", false)
	for path in ["res://scenes/shop/skin_shop.tscn", "res://scenes/minigame/fishing.tscn", "res://scenes/minigame/dodge_dash.tscn", "res://scenes/playtest/playtest.tscn"]:
		var sc: Node = load(path).instantiate()
		add_child(sc)
		await get_tree().process_frame
		check(sc != null, "신규 씬 로드: " + path.get_file())
		if path.ends_with("playtest.tscn"):
			var previous := GameState.dsp_buffer_size
			sc._phase = sc.Phase.PLAYING
			sc._finish_test()
			await press(KEY_ENTER)
			check(GameState.dsp_buffer_size == 32, "추천 설정 적용 시 오디오 버퍼 32")
			GameState.dsp_buffer_size = previous
		sc.queue_free()
		await get_tree().process_frame

	Game.play_bgm("town")
	var tutorial := preload("res://scenes/tutorial/tutorial.tscn").instantiate()
	add_child(tutorial)
	Dialogue._restore_music.call_deferred()
	await get_tree().process_frame
	check(Game._bgm.stream_paused, "대화 종료 후에도 튜토리얼에서 마을 음악 정지")
	for code in GameState.active_4k_keys():
		await press(code)
	tutorial._process(0.6)
	check(tutorial._step == 1, "네 키 확인 후 자동 진행")
	for step in [1, 2]:
		tutorial._process(7.1)
		check(tutorial._sub == tutorial.SubPhase.PLAY, "일반·롱노트 자동 시작 %d" % step)
		tutorial._hits = 12
		tutorial._on_chart_finished()
		tutorial._process(3.1)
		check(tutorial._step == step + 1, "통과 후 자동 진행 %d" % step)
	tutorial._process(15.1)
	check(tutorial._step == 4, "규칙 안내 후 완료 화면으로 자동 진행")
	tutorial.queue_free()
	await get_tree().process_frame
	check(not Game._bgm.stream_paused, "마을 음악 재개")

	GameState.key_preset = saved[0]
	GameState.post_fx_mode = saved[1]
	GameState.audio_offset_ms = saved[2]
	GameState.save_settings()
	print("DONE fails=%d" % fails)
	Game.stop_bgm()
	OS.delay_msec(150)
	await get_tree().process_frame
	get_tree().quit(1 if fails else 0)
