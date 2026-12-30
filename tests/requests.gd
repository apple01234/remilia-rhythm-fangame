extends Node
## 신청곡 보상과 게시판 → 전투 → 마을 복귀를 확인한다. 별도 user://에서 실행할 것.

const Requests := preload("res://data/song_requests.gd")

var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func press(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _ready() -> void:
	await get_tree().process_frame
	if GameState.has_save():
		push_error("신청곡 테스트는 빈 사용자 폴더에서 실행하세요.")
		get_tree().quit(1)
		return
	get_tree().current_scene = null
	GameState.reset()
	GameState.auto_play = false
	var menu := Game.MENU_SCENE.instantiate()
	check(menu._collection_text().contains("사돌 마을 연못") and menu._collection_text().contains("우체부 만나기"), "수집 시작 위치")
	GameState.flags = {"mail_got": true, "cub_town": true}
	check(menu._collection_text().contains("사돌이네 집") and menu._collection_text().contains("광부 동생"), "구조 보상과 다음 배달처")
	GameState.set_var("cubs_rewarded", 1)
	check(menu._collection_text().contains("고철 광산 3층"), "보상 수령 후 다음 구조 단서")
	menu.free()
	GameState.reset()
	var result := {"won": true, "auto_play": false, "practice": false, "max_combo": 49, "counts": {"MISS": 8, "PERFECT": 800}}
	check(not Requests.unlocked("b02"), "클리어 전에는 신청곡 잠금")
	for id in Requests.SONGS:
		if id != "b01":
			GameState.records[id] = 0.0
		var d := Requests.battle_def(id)
		check(not d.has("id") and not d.has("replay_id") and not d.has("forced_loss"), id + " 본편 진행과 분리")
		for option in d.forced_options:
			check(Options.ALL.has(option), id + " " + option)
	check(Battles.get_def("b07").gimmick.has("perfect_bonus_p"), "본편 황금 시장의 포인트 기믹 유지")
	check(Requests.reward("b02", result) == 1, "49콤보로 첫 별")
	result.max_combo = 50
	check(Requests.reward("b02", result) == 1 and Requests.stars("b02") == 2, "50콤보로 두 번째 별")
	check(Requests.reward("b02", result) == 0 and GameState.points == 80, "중복 보상 방지")
	check(Requests.grade("b03", result) == 2 and Requests.grade("b04", result) == 2, "MISS 상한과 PERFECT 하한 포함")
	result.counts = {"MISS": 9, "PERFECT": 799}
	check(Requests.grade("b03", result) == 1 and Requests.grade("b04", result) == 1, "추가 목표 미달")
	result.auto_play = true
	check(Requests.reward("b03", result) == 0, "AUTO 관람은 보상 없음")
	result.auto_play = false
	result.won = false
	check(Requests.reward("b03", result) == 0, "실패 시 보상 없음")
	result.won = true
	for id in ["b03", "b04", "b05", "b06"]:
		Requests.reward(id, result)
	check(not Requests.unlocked("b01"), "왕좌 승리와 5곡은 앵콜 잠금")
	GameState.records.erase("b12")
	Requests.reward("b07", result)
	check(not Requests.unlocked("b01"), "왕좌 승리 전에는 앵콜 잠금")
	GameState.records.b12 = 95.0
	check(Requests.unlocked("b01") and Battles.get_def("b01").forced_loss, "앵콜 해금 후에도 프롤로그 규칙 보존")

	Dialogue.auto_advance = true
	Dialogue.auto_choice = func(_q, _o): return 2
	await Game.change_map("town", Vector2i(9, 17), Vector2i.DOWN)
	GameState.options_equipped = ["onelife"]
	var before := GameState.points
	var story := GameState.records.duplicate()
	Game.run_event(Game.field.script_obj.broadcast_board)
	await get_tree().create_timer(0.3).timeout
	var board := get_tree().root.get_node("Requests")
	for step in 6:
		press(KEY_DOWN)
		await get_tree().process_frame
	await get_tree().process_frame
	check(board._list.get_selected_items()[0] == 12, "앵콜 선택")
	press(KEY_Z)
	await get_tree().create_timer(0.9).timeout
	var battle := get_tree().current_scene
	check(battle.get("_request_id") == "b01" and battle.options == ["lenient"], "방송 옵션만 적용")
	battle._on_judged("MISS", 0.0, 0)
	check(battle.player_hp == battle.player_max_hp, "앵콜 MISS 체력 보존")
	battle._on_judged("PERFECT", 1.0, 0)
	battle._on_chart_finished()
	await get_tree().create_timer(1.4).timeout
	check(battle._result == "win", "앵콜 50% 승리")
	press(KEY_Z)
	await get_tree().create_timer(1.2).timeout
	check(get_tree().root.has_node("Requests") and GameState.items.get("encore_tape") == 1, "마을 게시판으로 복귀 및 기념품 지급")
	press(KEY_X)
	await get_tree().process_frame
	check(not Game.busy and GameState.records == story and GameState.options_equipped == ["onelife"], "필드 조작, 본편 기록 및 장착 옵션 보존")
	GameState.reset()
	check(GameState.load_game() and Requests.cleared() == 6 and Requests.stars("b01") == 1 and GameState.points == before + 40 and GameState.items.get("encore_tape") == 1, "자동 저장 후 앵콜, 보상, 진행도 복원")
	Game.stop_bgm()
	OS.delay_msec(150)
	await get_tree().process_frame
	print("DONE fails=%d" % fails)
	get_tree().quit(1 if fails else 0)
