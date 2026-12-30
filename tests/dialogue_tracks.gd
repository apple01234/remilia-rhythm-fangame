extends Node

const PICKER := preload("res://scenes/song_select/song_select.tscn")
const LUNA := "res://data/dialogues/luna_backstage.dialogue"
var fails := 0
var choice := 0
var calls := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1

func _ready() -> void:
	await get_tree().process_frame
	GameState.reset()
	GameState.nickname = "한여름"
	GameState.set_custom_4k_keys(PackedInt32Array([KEY_S, KEY_D, KEY_L, KEY_SEMICOLON]))
	Dialogue.auto_advance = true
	await Dialogue.show_lines("사돌이", ["{player}, {keys} 맞지?"], Color.WHITE, "lion")
	var keys := GameState.key_text(GameState.active_4k_key_names())
	check(Dialogue._text.text == "한여름, %s 맞지?" % keys, "광장 이름 및 사용자 키 치환")
	Dialogue.auto_choice = func(q: String, opts: Array) -> int:
		calls += 1
		check(q.contains(GameState.nickname) and opts.size() == 4, "루나의 선택지와 호칭")
		return choice
	for stage in ["start", "luna_won", "b05", "b08", "b12"]:
		if stage == "luna_won":
			GameState.flags[stage] = true
		elif stage != "start":
			GameState.records[stage] = 90.0
		for i in range(4):
			choice = i
			await Dialogue.play_resource(LUNA)
			check(not Dialogue.is_open and not Dialogue._text.text.contains("{"), "루나 대화 종료 %s %d" % [stage, i])
	check(calls == 20, "루나 진행별 선택지 20회")
	var picker := PICKER.instantiate()
	add_child(picker)
	await get_tree().process_frame
	var archive_count := 0
	var previous := 0
	for item in picker._entries:
		if item.source != "추가곡":
			continue
		archive_count += 1
		var chart := RhythmChart.load(item.path, item.entry)
		var notes := chart.get_note_list()
		var valid := chart.get_error().is_empty() and chart.get_key_count() == 4 and not notes.is_empty()
		var last := [-1, -1, -1, -1]
		for n in notes:
			if n.time_ms <= last[n.lane]:
				valid = false
			last[n.lane] = maxf(n.time_ms, n.end_ms)
		if item.entry == "Light.osu":
			valid = valid and notes.size() < previous
		previous = notes.size()
		var b := Game.BATTLE_SCENE.instantiate()
		b.setup(picker.practice_battle(item))
		add_child(b)
		check(valid and b._sprite != null and b._enemy_id == b.def.enemy and item.duration_ms >= chart.get_last_note_ms() and not b._ended and b.playfield.get_failed_sound_count() == 0 and b.playfield.get_max_judgments() == notes.size()+chart.get_long_note_count(), item.label)
		b.queue_free()
		await get_tree().process_frame
	print("EXTRAS ",archive_count)
	if DirAccess.dir_exists_absolute("res://songs/extra"):
		var archives := 0
		for file in DirAccess.get_files_at("res://songs/extra"):
			if file.get_extension().to_lower() == "osz":
				archives += 1
		check(archive_count == archives*2, "추가곡별 일반·라이트 두 채보")
	picker.queue_free()
	Game.stop_bgm()
	await get_tree().process_frame
	print("DONE fails=%d" % fails)
	get_tree().quit(1 if fails else 0)
