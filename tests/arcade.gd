extends Node
## 패키지에 포함된 실제 채보와 사돌이 대화의 음악 전환을 검사한다.

var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func _ready() -> void:
	await get_tree().process_frame
	GameState.reset()
	var previous := 0.0
	for id in Battles.ALL:
		var d := Battles.get_def(id)
		var entries := RhythmChart.list_osz_charts(d.chart_path)
		if entries.size() != 1:
			check(false, id + " 채보 파일 수")
			continue
		var chart := RhythmChart.load(d.chart_path, entries[0])
		check(chart.get_error().is_empty() and chart.get_key_count() == 4 and chart.get_title() == d.song and chart.get_version().contains(d.tier) and is_equal_approx(chart.get_bpm(), d.bpm), id + " 곡 정보")
		var notes := chart.get_note_list()
		var last := [-1, -1, -1, -1]
		var valid := not notes.is_empty()
		for note in notes:
			if note.time_ms <= last[note.lane]:
				valid = false
			last[note.lane] = maxf(note.time_ms, note.end_ms)
		check(valid and chart.get_missing_sound_count() == 0, id + " 레인별 중첩 및 음원 누락 없음")
		if not notes.is_empty():
			var nps: float = notes.size() * 1000.0 / (notes[-1].time_ms - notes[0].time_ms)
			if id == "b02":
				var opening := 0
				for note in notes:
					if note.time_ms >= notes[0].time_ms + 30000:
						break
					opening += 1
				check(opening >= 135 and nps >= 5.5, "첫 대결 초반 30초에 %d개" % opening)
			if id == "b13":
				var ln_ratio: float = float(chart.get_long_note_count()) / maxf(1.0, float(notes.size()))
				check(ln_ratio >= 0.75 and nps >= 10.0, "b13 가래떡 신전 LN %.1f%% / %.1f NPS" % [ln_ratio * 100.0, nps])
			else:
				check(nps > previous and absf(nps - d.nps) < 2.5, "%s %.1f NPS" % [id, nps])
				if id != "b01":
					previous = nps
				if id in ["b09", "b10", "b11", "b12"]:
					check(chart.get_long_note_count() == 0, id + " 순수 Rice (LN 0개)")
		var b := Game.BATTLE_SCENE.instantiate()
		b.setup(d)
		add_child(b)
		check(not b._ended and b.playfield.get_failed_sound_count() == 0 and b.playfield.get_max_judgments() == notes.size() + chart.get_long_note_count(), id + " FMOD 재생 및 판정 수")
		b.queue_free()
		await get_tree().process_frame

	Game.play_bgm("town")
	# 사돌이 기본/중요 대사는 무음
	Dialogue.show_lines(Cast.name_of("lion"), ["잠깐, 조용히 들어."], Cast.color_of("lion"), "lion", "silence")
	await get_tree().process_frame
	check(not Game._showtime.playing and Game._bgm.stream_paused, "사돌이 중요 대사는 무음")
	Dialogue._advanced.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	# 쇼타임/놀림 대사는 쇼타임 BGM
	Dialogue.show_lines(Cast.name_of("lion"), ["쇼타임이다!", "크하하, 폭사했네!"], Cast.color_of("lion"), "lion", "showtime")
	await get_tree().process_frame
	check(Game._showtime.playing and Game._bgm.stream_paused, "사돌이 쇼타임 테마 시작")
	var stream := Game._showtime.get_stream_playback()
	Dialogue._advanced.emit()
	check(Game._showtime.get_stream_playback() == stream, "연속 대사는 처음부터 재생하지 않음")
	Dialogue._advanced.emit()
	await get_tree().process_frame
	Dialogue.choose(Cast.name_of("lion"), "쇼타임 한 판 할래?", ["응", "아니"], Cast.color_of("lion"), "lion", "showtime")
	await get_tree().process_frame
	check(Game._showtime.get_stream_playback() == stream, "선택지에서도 이어 재생")
	Dialogue._chosen.emit(1)
	await get_tree().process_frame
	await get_tree().process_frame
	check(not Game._showtime.playing and Game._bgm.playing and not Game._bgm.stream_paused, "마을 음악 복귀")
	Game.stop_bgm()
	# --fixed-fps에서도 오디오 스레드가 재생 객체를 정리할 실제 시간을 준다.
	OS.delay_msec(150)
	await get_tree().process_frame
	print("DONE fails=%d" % fails)
	get_tree().quit(1 if fails else 0)
