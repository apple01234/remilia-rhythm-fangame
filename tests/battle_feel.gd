extends Node
## 전투의 타격 연출, 타격음, 일시정지를 실제 키 입력으로 확인한다.
## 실행: godot --headless --path . res://tests/battle_feel.tscn

const BATTLE := preload("res://scenes/battle/battle.tscn")
const SONG := "res://songs/story/b05.osz"

var fails := 0
var keys: PackedInt32Array


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func key(code: int, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func tap(code: int) -> void:
	key(code, true)
	key(code, false)
	await get_tree().process_frame


func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func until(b: Node, ms: float) -> void:
	while b.playfield.get_song_time_ms() < ms:
		await get_tree().process_frame


func notes_of(path: String) -> Array:
	return RhythmChart.load(path, RhythmChart.list_osz_charts(path)[0]).get_note_list()


func make(path := SONG) -> Node:
	var b := BATTLE.instantiate()
	b.setup({"name": "연습", "chart_path": path, "attack": 5, "hp_ratio": 0.7})
	add_child(b)
	return b


func _ready() -> void:
	GameState.reset()
	keys = GameState.active_4k_keys()
	var notes: Array = notes_of(SONG)

	# 그림이 비어 있으면 판정이 나도 아무것도 보이지 않는다
	for id in ["hit_perfect", "hit_great", "hit_miss", "portal_warp"]:
		var image: Image = load("res://assets/vfx/%s.png" % id).get_image()
		check(not image.is_invisible() and image.get_used_rect().size.x > 24, "이펙트 그림 %s" % id)

	var b := make()
	check(b._hit_sounds.size() == 3, "타격음 3개를 리듬 엔진에 등록")
	check(b.playfield.play_hit_sound(b._hit_sounds["hit_perfect"], 0.5), "타격음을 리듬 엔진으로 낸다")
	check(not b.playfield.play_hit_sound(99, 0.5), "없는 타격음은 거절한다")

	var first: Dictionary = notes[0]
	await until(b, first.time_ms)
	key(keys[first.lane], true)
	check(b.combo == 1 and b._enemy_recoil > 0.5 and b._enemy_hits.size() == 1 and not b._sparks.is_empty(), "맞히면 적이 밀리고 불꽃이 튄다")
	key(keys[first.lane], false)
	b._on_judged("MISS", 0.0, 0)
	check(b._enemy_lunge > 0.0 and b._player_hurt > 0.0, "MISS면 적이 달려들고 내 HP 칸이 흔들린다")
	b._shield = true
	b._player_hurt = 0.0
	b._on_judged("MISS", 0.0, 0)
	check(b._guard_flash > 0.0 and b._player_hurt == 0.0, "방어 1회면 맞은 반응 대신 막은 표시")
	b.playfield.stop() # 뒤 노트를 놓쳐 다시 반응하지 않도록
	await wait(0.6)
	check(b._enemy_recoil == 0.0 and b._enemy_lunge == 0.0 and b._player_hurt == 0.0, "반응이 끝나면 제자리로 돌아온다")
	b.queue_free()

	# 일시정지: 곡, 노트, 판정이 모두 멈추고, 센 뒤 멈춘 자리에서 이어진다
	b = make()
	await until(b, first.time_ms - 400.0)
	await tap(KEY_ESCAPE)
	var stopped: float = b.playfield.get_song_time_ms()
	await wait(1.2)
	check(b._paused and absf(b.playfield.get_song_time_ms() - stopped) < 15.0, "ESC: 곡이 멈춘다 (%.1fms 흐름)" % (b.playfield.get_song_time_ms() - stopped))
	await tap(KEY_ESCAPE)
	check(b._pause_list == null and b._resume_label.visible and b._paused, "다시 ESC: 숫자를 센다")
	await wait(1.0)
	await tap(KEY_X)
	check(b._pause_list == null and b._resume_time > 0.0, "세는 동안 X(레인 키)를 눌러도 메뉴로 돌아가지 않는다")
	await tap(KEY_ESCAPE)
	check(b._pause_list != null and not b._resume_label.visible, "세는 동안 ESC면 메뉴로 돌아간다")
	await tap(KEY_Z)
	var from := Time.get_ticks_msec()
	while b._paused:
		await get_tree().process_frame
	var counted := Time.get_ticks_msec() - from
	var resumed: float = b.playfield.get_song_time_ms()
	check(absi(counted - 3000) < 150 and absf(resumed - stopped) < 30.0 and b.counts["MISS"] == 0, "3초 뒤 멈춘 자리에서 이어진다 (%dms, 차이 %.1fms)" % [counted, resumed - stopped])
	await until(b, first.time_ms)
	key(keys[first.lane], true)
	check(b.combo == 1, "이어진 뒤 첫 노트를 친다 (오차 %.1fms)" % b.playfield.get_last_hit_error_ms())
	key(keys[first.lane], false)
	var speed := GameState.display_speed()
	await tap(KEY_1 if speed > 1.0 else KEY_2)
	check(GameState.display_speed() != speed and b._track_info.text.contains("SPD %.1f" % GameState.display_speed()), "실시간 배속과 상단 표시가 일치한다")
	await tap(KEY_2 if speed > 1.0 else KEY_1)
	b.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await get_tree().process_frame
	check(b._paused and b._pause_list != null and b._pause_list.is_inside_tree(), "창 전환 시 곡이 멈추고 일시정지 메뉴가 열린다")
	var results := []
	b.finished.connect(func(r: String): results.append(r))
	await tap(KEY_F5)
	check(results == ["retry"], "멈춘 채 F5면 다시 시작한다")
	b.queue_free()

	# 롱노트를 누른 채 멈춤: 계속 누르고 있으면 이어지고, 떼고 있으면 놓친 것으로 본다
	var long: Dictionary = {}
	var long_song := ""
	for id in Battles.ALL:
		for n in notes_of(Battles.get_def(id)["chart_path"]):
			if n.end_ms - n.time_ms > 350.0 and (long.is_empty() or n.time_ms < long.time_ms):
				long = n
				long_song = Battles.get_def(id)["chart_path"]
	check(not long.is_empty(), "롱노트가 있는 곡 %s (%.0fms)" % [long_song.get_file(), long.get("time_ms", 0.0)])
	for keep in [true, false]:
		b = make(long_song)
		b.player_hp = 100000.0
		b.enemy_hp = 1.0e9
		b.playfield.offset_ms -= long.time_ms - 1000.0 # 롱노트 앞으로 건너뛴다
		await until(b, long.time_ms)
		key(keys[long.lane], true)
		await get_tree().process_frame
		check(b.playfield.is_lane_holding(long.lane), "롱노트를 누르고 있다")
		b._open_pause()
		if not keep:
			key(keys[long.lane], false)
		var before: int = b.counts["MISS"]
		b._start_resume()
		while b._paused:
			await get_tree().process_frame
		check(b.playfield.is_lane_holding(long.lane) == keep and b.counts["MISS"] == before + (0 if keep else 1),
			"  이어 할 때 키를 %s 있으면 %s" % (["누르고", "롱노트가 이어진다"] if keep else ["떼고", "놓친 것으로 본다"]))
		if keep:
			await until(b, long.end_ms - 80.0)
			var early: int = b.fast_count
			var judged: int = b._judged_count
			key(keys[long.lane], false)
			check(b._judged_count == judged + 1 and b.fast_count == early and is_nan(b.playfield.get_last_hit_error_ms()),
				"롱노트를 일찍 떼면 끝 판정만 남고 FAST에는 잡히지 않는다")
		b.queue_free()

	b = make()
	b.finished.connect(func(r: String): results.append(r))
	b._on_judged("GOOD", 0.4, 1)
	b._on_chart_finished()
	await wait(0.6)
	check(b.result_label.text == "목표 정확도 미달" and b.player_hp > 0, "체력이 남은 실패는 정확도 미달로 표시")
	results.clear()
	await tap(KEY_F5)
	await tap(KEY_Z)
	check(results == ["retry"], "결과에서 F5로 바로 재도전하고 중복 입력을 무시한다")
	b.queue_free()

	# 마지막 일격을 보여 준 뒤 결과창 (목표 정확도 달성으로 곡 종료 승리)
	b = make()
	b._on_judged("PERFECT", 1.0, 0)
	b._on_chart_finished()
	check(b._ended and b._blow > 0.0 and not b.result_label.visible, "마지막 일격: 결과창보다 먼저 보인다")
	await wait(0.9)
	check(b.result_label.visible, "그 뒤에 결과창이 뜬다")
	b.queue_free()

	await get_tree().process_frame
	print("DONE fails=%d" % fails)
	# 승리 효과음이 아직 나오는 중이다. 멈추고 오디오 스레드가 정리할 시간을 준다
	for p in Game._sfx_pool:
		p.stop()
	OS.delay_msec(150)
	await get_tree().process_frame
	get_tree().quit(1 if fails else 0)
