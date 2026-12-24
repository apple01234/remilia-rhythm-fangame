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
	while b.playfield.get_song_time_ms() < note.time_ms:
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

	var b := make("b02", ["lenient", "tough"])
	check(is_equal_approx(b.playfield.judge_scale, 1.25), "느긋한 판정: 판정 범위 1.25배")
	check(b.player_max_hp == 150.0 and b.player_hp == 150.0, "강철 체력: HP 150")
	check(b.option_label.text.contains("느긋한 판정"), "옵션 표시")
	b.queue_free()

	b = make("b02", ["mirror", "fade"])
	check(b.playfield.lane_map == PackedInt32Array([3, 2, 1, 0]), "미러: 레인 뒤집기")
	check(is_equal_approx(b.playfield.fade_in, 0.45), "페이드 인")
	b.queue_free()

	b = make("b02", ["fast", "combo"])
	check(is_equal_approx(b.playfield.scroll_speed, 1.5), "고속: 1.5배")
	check(b._combo_mult == 1.5, "콤보 부스터")
	b.queue_free()

	b = make("b02", ["heal", "onelife"])
	b.player_hp = 50.0
	b._on_judged("PERFECT", 1.0, 0)
	check(b.player_hp == 51.0, "회복 리듬: PERFECT마다 HP 1")
	b._on_judged("MISS", 0.0, 0)
	check(b.player_hp == 0.0 and b._ended, "원라이프: MISS 한 번에 패배")
	b.queue_free()

	b = make("b10", [])
	var sorted := Array(b.playfield.lane_map)
	sorted.sort()
	check(b.options.has("random") and sorted == [0, 1, 2, 3], "룰렛 마술사: 랜덤 강제")
	b.queue_free()

	# 퍼센트 판정과 RUSH: 모두 100%면 RUSH가 오르고, MISS면 x1로 돌아간다
	b = make("b02", [])
	for i in 30:
		b._on_judged("PERFECT", 1.0, i % 4)
	check(b.rush_level == 2 and b.judge_label.text == "100%", "RUSH x2, 100% 표시")
	b._on_judged("MISS", 0.0, 0)
	check(b.rush_level == 1 and b.rush_gauge == 0.0 and b.judge_label.text == "MISS", "MISS면 RUSH 초기화")
	check(b.rank_of(99.5) == "S+" and b.rank_of(94.0) == "A" and b.rank_of(50.0) == "D", "결과 등급")
	b.queue_free()

	# 최종전(적 HP 비율이 가장 높음)도 평균 80%로 치면 곡이 끝나기 전에 이긴다
	for rate in [1.0, 0.8]:
		b = make("b12", [])
		var n: int = b.playfield.get_max_judgments()
		for i in n:
			if b._ended:
				break
			b._on_judged("GREAT", rate, i % 4)
		check(b._ended and b.enemy_hp <= 0.0, "b12: 모두 %d%%로 치면 승리" % int(rate * 100))
		b.queue_free()

	b = make("b01", [])
	check(b.enemy_max_hp > b._perfect_damage(b.playfield.get_max_judgments()), "프롤로그: 만점이어도 이길 수 없다")
	b.queue_free()

	# 자유곡에는 장착 옵션이 붙지 않는다
	GameState.options_equipped = ["mirror"]
	b = BATTLE.instantiate()
	b.setup({"name": "연습", "chart_path": "res://songs/story/b02.osz", "attack": 0, "hp_ratio": 0.7})
	add_child(b)
	check(b.options.is_empty() and b.playfield.lane_map.is_empty(), "자유곡: 옵션 없음")
	b.queue_free()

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
	b = make("b02", [])
	check(b.playfield.get("audio_output_mode") == 1, "오디오 출력 설정")
	check(b.playfield.get("dsp_buffer_size") == 128, "버퍼 크기 설정")
	check(b.playfield.get("visual_offset_ms") == 30.0, "시각 오프셋 설정")
	b.queue_free()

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
	GameState.equip_skin("note_classic", true)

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

	await get_tree().process_frame
	print("DONE fails=%d" % fails)
	get_tree().quit(1 if fails else 0)
