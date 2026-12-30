extends Node
## 룰렛 옵션이 전투에 반영되는지, 승리 포인트 배율이 맞는지 본다.
## 실행: godot --headless --path . res://tests/battle_options.tscn

const BATTLE := preload("res://scenes/battle/battle.tscn")

var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func make(id: String, equipped: Array) -> Node:
	GameState.options_equipped = equipped
	var b := BATTLE.instantiate()
	b.setup(Battles.get_def(id))
	add_child(b)
	return b


## 첫 노트를 실제 키 입력으로 쳐서 판정과 타이밍 오차를 확인한다
func press_first_note(b: Node, keys: Array) -> void:
	var chart := RhythmChart.load("res://songs/story/b02.osz", RhythmChart.list_osz_charts("res://songs/story/b02.osz")[0])
	var note: Dictionary = chart.get_note_list()[0]
	var deadline := Time.get_ticks_msec() + 10000
	while b.playfield.get_song_time_ms() < note.time_ms:
		if Time.get_ticks_msec() > deadline:
			check(false, "첫 노트 대기 시간 초과")
			return
		await get_tree().process_frame
	var event := InputEventKey.new()
	event.physical_keycode = keys[note.lane]
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	var err := float(b.playfield.call("get_last_hit_error_ms"))
	check(b.combo == 1 and absf(err) < 60.0, "  첫 노트를 새 키로 판정 (오차 %.1fms)" % err)
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _ready() -> void:
	await get_tree().process_frame
	GameState.reset()
	GameState.scroll_speed = 1.0
	var saved_auto := GameState.auto_play
	GameState.auto_play = false

	var b := make("b02", ["lenient", "tough"])
	check(is_equal_approx(b.playfield.judge_scale, 1.25), "느긋한 판정: 판정 범위 1.25배")
	check(b.player_max_hp == 150.0 and b.player_hp == 150.0, "강철 체력: HP 150")
	check(b.option_label.text.contains("느긋한 판정"), "옵션 표시")
	b.queue_free()
	await get_tree().process_frame

	b = make("b02", ["mirror", "fade"])
	check(b.playfield.lane_map == PackedInt32Array([3, 2, 1, 0]), "미러: 레인 뒤집기")
	check(is_equal_approx(b.playfield.fade_in, 0.45), "페이드 인")
	b.queue_free()
	await get_tree().process_frame

	b = make("b02", ["fast", "combo"])
	check(is_equal_approx(b.playfield.scroll_speed, 1.5), "고속: 1.5배")
	check(b._combo_mult == 1.5, "콤보 부스터")
	b.queue_free()
	await get_tree().process_frame

	b = make("b02", ["heal", "onelife"])
	b.player_hp = 50.0
	b._on_judged("PERFECT", 1.0, 0)
	check(is_equal_approx(b.player_hp, 50.5), "회복 리듬: PERFECT마다 최대 HP의 0.5%")
	b._on_judged("MISS", 0.0, 0)
	check(b.player_hp == 0.0 and b._ended and b.result_label.text == "체력 소진", "원라이프: MISS 한 번에 패배")
	b.queue_free()
	await get_tree().process_frame

	b = make("b02", ["heal", "tough"])
	b.player_hp = 149.0
	b._on_judged("GREAT", 0.9, 0)
	check(b.player_hp == 149.0, "회복 리듬: GREAT는 회복 없음")
	b._on_judged("PERFECT", 1.0, 0)
	check(b.player_hp == 149.75, "회복 리듬: 강철 체력과 함께 쓰면 0.75 회복")
	b._on_judged("PERFECT", 1.0, 0)
	check(b.player_hp == 150.0, "회복 리듬: 최대 HP 제한")
	b.queue_free()
	await get_tree().process_frame

	b = make("b10", [])
	check(not b.options.has("random") and b._gimmick_def.is_empty(), "Ramma(b10): 기믹 및 강제 랜덤 없음")
	b.queue_free()
	await get_tree().process_frame

	# 퍼센트 판정과 RUSH: 모두 100%면 RUSH가 오르고, MISS면 x1로 돌아가고 적 피격 연출도 초기화된다
	b = make("b02", [])
	for i in 30:
		b._on_judged("PERFECT", 1.0, i % 4)
	check(b.rush_level == 2 and b.judge_label.text == "100%", "RUSH x2, 100% 표시")
	b._on_judged("MISS", 0.0, 0)
	check(b.rush_level == 1 and b.rush_gauge == 0.0 and b.judge_label.text == "MISS", "MISS면 RUSH 초기화")
	check(b._enemy_recoil == 0.0 and b._enemy_flash == 0.0 and b._enemy_hits.is_empty(), "MISS면 적 피격 연출 즉시 초기화")
	check(b.rank_of(99.5) == "S+" and b.rank_of(94.0) == "A" and b.rank_of(50.0) == "D", "결과 등급")
	b.queue_free()
	await get_tree().process_frame

	# 목표 정확도 판정: 곡이 끝날 때 목표(b12=94%) 이상이면 승리, 미만이면 패배
	for pair in [[1.0, true], [0.85, false]]:
		var rate: float = pair[0]
		var expect_win: bool = pair[1]
		b = make("b12", [])
		for i in 10:
			b._on_judged("PERFECT" if rate >= 1.0 else "GREAT", rate, i % 4)
		check(not b._ended, "b12: 곡 도중에는 정확도 달성해도 즉시 끝나지 않는다")
		b._on_chart_finished()
		var got_win: bool = b._ended and ((b.enemy_hp <= 0.0) == expect_win) and (b._blow_on_enemy == expect_win)
		check(got_win, "b12: 곡 종료 시 %.0f%% -> %s" % [rate * 100.0, "승리" if expect_win else "패배"])
		b.queue_free()
		await get_tree().process_frame

	b = make("b01", [])
	b._on_judged("PERFECT", 1.0, 0)
	b._on_chart_finished()
	check(b._ended and not b._blow_on_enemy and b.enemy_hp == 100.0, "프롤로그: 강제 패배 전투")
	check(not b._can_retry and b.result_label.text == "첫 대결 종료", "프롤로그는 재도전 없이 스토리 진행")
	b.queue_free()
	await get_tree().process_frame

	# 자유곡에는 장착 옵션이 붙지 않는다
	GameState.options_equipped = ["mirror"]
	b = BATTLE.instantiate()
	b.setup({"name": "연습", "chart_path": "res://songs/story/b02.osz", "attack": 0, "hp_ratio": 0.7})
	add_child(b)
	check(b.options.is_empty() and b.playfield.lane_map.is_empty(), "자유곡: 옵션 없음")
	check(b._sprite != null and b._enemy_id == "luna", "상대가 없는 연습곡은 루나 전투 그림을 쓴다")
	b.queue_free()
	await get_tree().process_frame
	b = BATTLE.instantiate()
	b.setup({"enemy": "challenger", "chart_path": "res://songs/story/b02.osz", "practice_no_fail": true})
	add_child(b)
	check(b._sprite != null and b._enemy_id == "luna" and b.enemy_label.text == Cast.name_of("luna"), "전투 그림이 없는 도전자 대신 루나가 등장한다")
	b.queue_free()
	await get_tree().process_frame

	# 설정 화면의 값이 리듬 엔진까지 전달되는지 (엔진 파일이 예전 빌드면 여기서 걸린다)
	var saved := [GameState.audio_output_mode, GameState.dsp_buffer_size, GameState.visual_offset_ms, GameState.key_preset]
	GameState.options_equipped = []
	GameState.audio_output_mode = 1
	GameState.dsp_buffer_size = 128
	GameState.visual_offset_ms = 30.0
	for preset in GameState.KEY_PRESET_CODES.size():
		GameState.key_preset = preset
		b = make("b02", [])
		check(b.playfield.get("custom_keys") == GameState.active_4k_keys(), "키 배치: %s" % GameState.KEY_PRESET_NAMES[preset])
		check("".join(b.playfield.get_key_names()) == GameState.KEY_PRESET_NAMES[preset].replace(" ", ""), "  레인 아래 키 표시")
		await press_first_note(b, GameState.KEY_PRESET_CODES[preset])
		b.queue_free()
		await get_tree().process_frame
	b = make("b02", [])
	check(b.playfield.get("audio_output_mode") == 1, "오디오 출력 설정")
	check(b.playfield.get("dsp_buffer_size") == 128, "버퍼 크기 설정")
	check(b.playfield.get("visual_offset_ms") == 30.0, "시각 오프셋 설정")
	b.queue_free()
	await get_tree().process_frame

	# 오디오 버퍼 32, 직접 설정 4키, 노트 스킨 전달 확인
	GameState.dsp_buffer_size = 32
	GameState.set_custom_4k_keys(PackedInt32Array([KEY_Q, KEY_W, KEY_O, KEY_P]))
	GameState.add_skin("note_scarlet")
	GameState.equip_skin("note_scarlet", true)
	b = make("b02", [])
	check(b.playfield.get("dsp_buffer_size") == 32, "오디오 버퍼 크기 32 지원")
	check(b.playfield.get("custom_keys") == PackedInt32Array([KEY_Q, KEY_W, KEY_O, KEY_P]), "커스텀 4키 배치 전달")
	check(b.playfield.get("note_skin") == 1, "노트 스킨 전달 (note_scarlet=1)")
	b.queue_free()
	await get_tree().process_frame
	GameState.equip_skin("note_classic", true)

	# 키빔 OFF, 써클 노트 모양/스킨, 텍스트 패슬가이드 제거, 보스 기믹(b02~b08) 및 b09+ 무-기믹 확인
	var saved_extra := [GameState.key_beam, GameState.note_shape, GameState.combo_y_offset, GameState.judge_y_offset, GameState.indicator_y_offset]
	var saved_visibility := [GameState.show_combo, GameState.show_judge]
	GameState.show_combo = false
	GameState.show_judge = false
	GameState.key_beam = false
	GameState.note_shape = 1
	GameState.combo_y_offset = 40.0
	GameState.judge_y_offset = -30.0
	GameState.indicator_y_offset = -50.0
	b = make("b02", [])
	b._show_judge(1.0)
	b._show_combo()
	check(not b.judge_label.visible and not b.combo_label.visible and b._judge_tween == null and b._combo_tween == null, "숨긴 콤보와 판정은 표시 연출 생략")
	GameState.show_combo = saved_visibility[0]
	GameState.show_judge = saved_visibility[1]
	check(b.playfield.get("key_beam") == false, "키빔 OFF 전달")
	check(b.playfield.get("note_shape") == 1, "써클 노트 모양(note_shape=1) 전달")
	check(is_equal_approx(b.combo_label.position.y, 210.0) and is_equal_approx(b.judge_label.position.y, 350.0), "콤보/판정 Y 위치 보정 반영")
	check(not ("_fast_slow_label" in b), "텍스트 패슬가이드 제거됨")
	b.queue_free()
	await get_tree().process_frame

	GameState.note_shape = 0
	GameState.add_skin("note_circle_prism")
	GameState.equip_skin("note_circle_prism", true)
	b = make("b02", [])
	check(b.playfield.get("note_shape") == 1, "써클 프리즘 스킨 장착 시 CIRCLE 모양 적용")
	b.queue_free()
	await get_tree().process_frame
	GameState.equip_skin("note_classic", true)

	for gid in ["b02", "b08"]:
		b = make(gid, [])
		var base_spd: float = b.playfield.scroll_speed
		var base_fade: float = b.playfield.fade_in
		var base_js: float = b.playfield.judge_scale
		b._show_gimmick_warning(3.0)
		check(b._gimmick_banner.visible and b._gimmick_banner.text.contains("후 기믹"), "%s KALPA 예고 배너 표시" % gid)
		b._trigger_boss_gimmick()
		var changed: bool = not is_equal_approx(b.playfield.scroll_speed, base_spd) or not is_equal_approx(b.playfield.fade_in, base_fade) or not is_equal_approx(b.playfield.judge_scale, base_js)
		check(changed and b._gimmick_banner.visible, "%s 보스 기믹 발동 및 배너 표시" % gid)
		b._end_boss_gimmick()
		check(is_equal_approx(b.playfield.scroll_speed, base_spd) and is_equal_approx(b.playfield.fade_in, base_fade) and is_equal_approx(b.playfield.judge_scale, base_js) and not b._gimmick_banner.visible, "%s 보스 기믹 종료 후 원복" % gid)
		b.queue_free()
		await get_tree().process_frame

	for gid in ["b09", "b10", "b11", "b12", "b13"]:
		b = make(gid, [])
		check(b._gimmick_def.is_empty(), "%s Reta 이상: 기믹 없음" % gid)
		b.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame

	GameState.key_beam = saved_extra[0]
	GameState.note_shape = saved_extra[1]
	GameState.combo_y_offset = saved_extra[2]
	GameState.judge_y_offset = saved_extra[3]
	GameState.indicator_y_offset = saved_extra[4]

	GameState.audio_output_mode = saved[0]
	GameState.dsp_buffer_size = saved[1]
	GameState.visual_offset_ms = saved[2]
	GameState.key_preset = saved[3]

	# 포인트 배율: 랜덤(1.2) x 원라이프(1.5), 다시 이기면 0.3배
	GameState.points = 0
	GameState.options_equipped = ["random", "onelife"]
	var first := Game.record_win(Battles.get_def("b03"), 90.0)
	var again := Game.record_win(Battles.get_def("b03"), 95.0)
	check(first == 216 and again == 65 and GameState.records["b03"] == 95.0, "승리 포인트 %d, 재승리 %d" % [first, again])

	var jukebox := preload("res://scenes/jukebox/jukebox.tscn").instantiate()
	add_child(jukebox)
	var pick := {}
	jukebox.closed.connect(func(value): pick.merge(value))
	jukebox._launch_selected()
	jukebox.queue_free()
	var replay: Dictionary = pick.battle_def
	var points := GameState.points
	check(not replay.has("id") and replay.replay_id == "b03", "주크박스는 해금한 곡을 자유 연주로 시작")
	for rate in [96.0, 83.0, 0.0]:
		Game.record_win(replay, rate)
	check(GameState.records.b03 == 96.0 and GameState.points == points, "주크박스는 포인트 없이 최고 기록만 갱신")
	Game.record_win({"replay_id": "b04"}, 100.0)
	check(not GameState.won("b04"), "리플레이로 미해금 곡을 열지 않는다")

	var once := Battles.get_def("b03")
	once["auto_once"] = true
	b = BATTLE.instantiate()
	b.setup(once)
	add_child(b)
	check(b.playfield.auto_play and not GameState.auto_play, "이번 곡만 AUTO는 설정을 바꾸지 않는다")
	b.queue_free()
	await get_tree().process_frame

	GameState.auto_play = true
	b = make("b02", [])
	var path: String = b.def.chart_path
	var chart := RhythmChart.load(path, RhythmChart.list_osz_charts(path)[0])
	for note in chart.get_note_list():
		if note.end_ms - note.time_ms > 350:
			b.playfield.offset_ms += b.playfield.get_song_time_ms() - note.time_ms - 50.0
			await get_tree().process_frame
			b.playfield.set_paused(true)
			b.playfield.set_paused(false)
			check(b.playfield.is_lane_holding(note.lane), "AUTO: 일시정지 후에도 롱노트 유지")
			break
	b.playfield.offset_ms -= chart.get_last_note_ms() + 2000.0
	await get_tree().process_frame
	check(b._ended and b.counts.PERFECT == b.playfield.get_max_judgments(), "AUTO: 탭과 롱노트 시작·끝 모두 PERFECT")
	check(b.result_label.text.contains("AUTO") and GameState.won("b02") and GameState.records.b02 == 0.0, "AUTO: 클리어만 기록")
	b.queue_free()
	await get_tree().process_frame
	b = make("b03", [])
	b._on_judged("PERFECT", 1.0, 0)
	b._on_chart_finished()
	check(GameState.records.b03 == 96.0, "AUTO: 직접 연주한 기록 보존")
	b.queue_free()
	await get_tree().process_frame
	GameState.options_equipped = ["mirror", "random"]
	check(Game.record_win(Battles.get_def("b04"), 90.0) == 168, "랜덤이 미러보다 우선하며 배율은 하나만 적용")
	check(Game.record_win(Battles.get_def("b05"), 0.0, 1) == 140, "AUTO는 위험 옵션 추가 보상 없음")
	Game.record_win(replay, 95.0, 4)
	Game.record_win(replay, 0.0, 1)
	check(GameState.medal("b03") == 4 and GameState.records.b03 == 96.0, "풀콤보와 최고 정확도는 별도로 보존")
	var before := GameState.points
	var total := 0
	var practice := Battles.get_def("b02")
	practice.erase("id")
	practice["replay_id"] = "b02"
	practice["practice_no_fail"] = true
	practice["jukebox_options"] = ["onelife"]
	for part in [1, 2, 3]:
		practice["practice_part"] = part
		b = BATTLE.instantiate()
		b.setup(practice)
		add_child(b)
		var count: int = b.playfield.get_max_judgments()
		total += count
		b._on_judged("MISS", 0.0, 0)
		check(not b._ended and b.player_hp > 0, "구간 연습은 원라이프에서도 탈락하지 않는다")
		b.playfield.offset_ms = -b._length_ms - 5000
		for frame in 10:
			await get_tree().process_frame
			if b._ended:
				break
		check(count > 0 and b._ended and b.counts.PERFECT == count, "연습 %d구간 판정 및 종료" % part)
		b.queue_free()
		await get_tree().process_frame
	var expected := 0
	for note in chart.get_note_list():
		expected += 2 if note.end_ms > note.time_ms else 1
	check(total == expected, "세 구간의 롱노트 포함 전체 판정 수 일치")
	check(GameState.records.b02 == 0.0 and GameState.medal("b02") == 1 and GameState.points == before, "연습은 기록·메달·포인트 제외")
	GameState.auto_play = saved_auto

	await get_tree().process_frame
	print("DONE fails=%d" % fails)
	get_tree().quit(1 if fails else 0)
