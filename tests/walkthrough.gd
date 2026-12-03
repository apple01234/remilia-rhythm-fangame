extends Node
## 새 게임부터 엔딩까지 자동 진행 테스트.
## 전투는 곡 없이 이긴 것으로 처리하고(Game.debug_auto_win), 대사는 바로 넘긴다(Dialogue.auto_advance).
## 이동은 실제 플레이어 이동(player.step)으로 하며, 길은 너비 우선 탐색으로 찾는다.
## 실행: godot --headless --path . res://tests/walkthrough.tscn

const DIRS := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const LETTER := {"u": Vector2i.UP, "d": Vector2i.DOWN, "l": Vector2i.LEFT, "r": Vector2i.RIGHT}

## 선택지 자동 응답: 질문에 이 글자가 들어 있으면 그 번호를 고른다. 없으면 0
var answers := {}
var fails := 0


func _ready() -> void:
	await get_tree().process_frame
	get_tree().current_scene = null # 맵 이동이 이 노드를 지우지 않도록
	Dialogue.auto_advance = true
	Dialogue.auto_choice = func(q: String, _o: Array) -> int:
		for key in answers:
			if q.contains(key):
				return answers[key]
		return 0
	Game.debug_auto_win = true
	await run()
	print("DONE fails=%d playtime=%s" % [fails, GameState.format_time(GameState.playtime)])
	get_tree().quit(1 if fails else 0)


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


# ---------------------------------------------------------------- 도우미

func field() -> Field:
	return Game.field


func me() -> Vector2i:
	return Field.pos_to_cell(field().player.position)


func idle() -> void:
	for i in 3:
		await get_tree().process_frame
	while Game.busy or Dialogue.is_open or field() == null or field().player.moving:
		await get_tree().process_frame
	await get_tree().process_frame


func mark(m: String) -> Vector2i:
	return field().marks[m][0]


func _freeze_cars() -> void:
	for a in field().actors.get_children():
		if a is Actor and a.kind == "car":
			a.data["period"] = 1.0e9


## 한 칸 이동 결과 (얼음 미끄러짐 포함). 못 가면 null
func _next(c: Vector2i, d: Vector2i, target: Vector2i) -> Variant:
	var f := field()
	var n := c + d
	if f.is_blocked(n):
		return null
	for a in f.actors_at(n):
		if a.on_step.is_valid() and n != target:
			return null
	while f.is_ice(n):
		var m := n + d
		if f.is_blocked(m) or f.actor_at(m) != null:
			break
		n = m
	return n


func _path(target: Vector2i) -> Array:
	var start := me()
	var prev := {start: null}
	var queue := [start]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		if c == target:
			var dirs := []
			while prev[c] != null:
				dirs.push_front(prev[c][1])
				c = prev[c][0]
			return dirs
		for d in DIRS:
			var n = _next(c, d, target)
			if n != null and not prev.has(n):
				prev[n] = [c, d]
				queue.append(n)
	return [null]


## target 칸으로 걸어간다. 그 칸의 밟는 이벤트도 실행된다
func goto(target: Vector2i) -> bool:
	_freeze_cars()
	var map := field().map_id
	var dirs := _path(target)
	if dirs == [null]:
		check(false, "%s: %s에서 %s로 가는 길이 없다" % [map, me(), target])
		return false
	for d in dirs:
		await field().player.step(d)
		await idle()
		if field().map_id != map:
			return true
	return true


## 방향 글자대로 걷기 (퍼즐 풀이용)
func walk(path: String) -> void:
	for ch in path:
		await field().player.step(LETTER[ch])
		await idle()


## cell의 물체 옆으로 가서 조사한다
func talk(cell: Vector2i) -> void:
	var best := []
	for d in DIRS:
		var p := _path(cell - d)
		if p != [null] and (best.is_empty() or p.size() < best[0].size()):
			best = [p, d]
	if best.is_empty():
		check(false, "%s: %s 옆으로 갈 수 없다" % [field().map_id, cell])
		return
	await goto(cell - best[1])
	field().player.facing = best[1]
	var a := field().actor_at(cell)
	if a == null or not a.on_interact.is_valid():
		check(false, "%s: %s에 조사할 것이 없다" % [field().map_id, cell])
		return
	await Game.run_event(a.on_interact)
	await idle()


func talk_mark(m: String) -> void:
	await talk(mark(m))


## 문, 출구, 발판 등을 밟는다
func step_on(cell: Vector2i) -> void:
	await goto(cell)
	await idle()


func expect_map(id: String) -> void:
	await idle()
	check(field().map_id == id, "맵 %s (지금 %s)" % [id, field().map_id])


## 래더 게이트로 이동
func gate_to(region_map: String) -> void:
	var names := []
	for r in World.open_regions():
		if r[1] != field().map_id:
			names.append(r[1])
	answers["래더 게이트"] = names.find(region_map)
	check(answers["래더 게이트"] >= 0, "래더 게이트에 %s가 열려 있다" % region_map)
	await step_on(mark("%"))
	answers.erase("래더 게이트")
	await expect_map(region_map)


## 바위를 dir 방향으로 n칸 민다
func push(boulder: Vector2i, dir: Vector2i, n: int) -> void:
	for i in n:
		await goto(boulder - dir)
		await field().player.step(dir)
		await idle()
		boulder += dir
	var ok := false
	for a in field().actors_at(boulder):
		ok = ok or a.kind == "boulder"
	check(ok, "%s: 바위가 %s에 있다" % [field().map_id, boulder])


# ---------------------------------------------------------------- 진행

func run() -> void:
	Game.new_game()
	await expect_map("prologue")
	# 프롤로그: 앞으로 걸으면 REMILIA 이벤트
	await goto(mark("!"))
	await expect_map("lion_house")
	check(not GameState.won("b01") and GameState.flag("met_lion"), "프롤로그: 강제 패배 뒤 사자 합류")

	await step_on(Vector2i(5, 6))
	await expect_map("town")
	await talk_mark("1") # 촌장 100 P
	check(GameState.points == 100, "촌장 선물 100 P")
	await talk_mark("0") # 우체부: 편지 4통
	check(GameState.flag("mail_got") and GameState.items.has("letters"), "우체부 편지 받기")
	await talk_mark("&")
	await talk_mark("9") # 광산 수습생
	check(GameState.won("b02"), "b02 광산 수습생")
	await step_on(mark(">"))
	await expect_map("mine_entrance")

	# Iron
	await talk_mark("4") # 의뢰: 광맥 조각
	await step_on(Vector2i(9, 0))
	await expect_map("mine_1")
	await push(mark("3"), Vector2i.LEFT, 2)
	await push(mark("3") + Vector2i(-2, 0), Vector2i.UP, 3)
	await push(mark("4"), Vector2i.RIGHT, 2)
	await push(mark("4") + Vector2i(2, 0), Vector2i.UP, 3)
	check(GameState.flag("mine1_gate"), "광산 1층 바위 퍼즐")
	await talk_mark("5")
	check(GameState.items.has("lunchbox"), "도시락")
	await step_on(mark("7"))
	await step_on(mark(">"))
	await expect_map("mine_2")
	await talk_mark("1")
	await talk_mark("2")
	await talk_mark("4")
	await talk_mark("?")
	check(GameState.flag("mine_door"), "광산 2층 문")
	await step_on(mark("5"))
	await step_on(mark(">"))
	await expect_map("mine_3")
	await push(Vector2i(5, 7), Vector2i.RIGHT, 8)
	await push(Vector2i(11, 5), Vector2i.RIGHT, 3)
	await push(Vector2i(3, 6), Vector2i.UP, 1)
	await push(Vector2i(3, 5), Vector2i.RIGHT, 1)
	await push(Vector2i(4, 5), Vector2i.UP, 2)
	await push(Vector2i(4, 3), Vector2i.RIGHT, 2)
	await push(Vector2i(14, 5), Vector2i.UP, 2)
	check(GameState.flag("mine3_gate"), "광산 3층 바위 퍼즐")
	await step_on(mark("5"))
	await talk_mark("4")
	await talk_mark("!")
	await step_on(mark(">"))
	await expect_map("mine_boss")
	await talk_mark("2")
	await talk_mark("1")
	check(GameState.won("b03") and GameState.tier == 1, "b03 광산 반장, Iron 승급")
	for i in 4:
		await step_on(mark("<"))
	await expect_map("mine_entrance")
	await talk_mark("1")
	check(GameState.flag("lunch_done"), "도시락 퀘스트")
	await talk_mark("4")
	check(Errands.done("ore"), "의뢰: 광맥 조각")
	await gate_to("town")

	# Bronze
	await gate_to("highway_1")
	await talk_mark("3") # 의뢰: 목격자 진술
	await talk_mark("4")
	await talk_mark("1")
	await talk_mark("!")
	await step_on(mark("2"))
	await step_on(mark(">"))
	await expect_map("highway_2")
	await step_on(mark("2"))
	await step_on(mark("3"))
	check(GameState.items.has("blackbox") and not GameState.items.has("blackbox_chip"), "블랙박스 완성")
	await talk_mark("4")
	await talk_mark("!")
	await step_on(mark(">"))
	await expect_map("highway_4")
	await talk_mark("?")
	check(not GameState.flag("hw4_toll"), "톨게이트: 도장 없이는 닫혀 있다")
	for m in ["1", "2", "3", "5", "?"]:
		await talk_mark(m)
	check(GameState.flag("hw4_toll"), "톨게이트 도장 3개")
	await talk_mark("4")
	await talk_mark("!")
	await step_on(mark(">"))
	await expect_map("highway_3")
	await talk_mark("2")
	await talk_mark("1")
	check(GameState.won("b04") and GameState.tier == 2, "b04 렉카 기사, Bronze 승급")
	for i in 3:
		await step_on(mark("<"))
	await expect_map("highway_1")
	answers.merge({"몇 시": 1, "무슨 색": 0, "떨어진 물건": 2})
	await talk_mark("3")
	check(Errands.done("witness"), "의뢰: 목격자 진술")
	await gate_to("town")
	await talk_mark("_")
	check(GameState.won("b05"), "b05 사자")

	# Silver
	await gate_to("lake_shore")
	await talk_mark("3") # 의뢰: 개구리 합창단
	await talk_mark("4")
	await talk_mark("1")
	await talk_mark("2")
	await step_on(mark(">"))
	await expect_map("lake_islands")
	await talk_mark("6")
	await talk_mark("1")
	await talk_mark("2")
	answers["살짝"] = 1
	answers["쑥"] = 0
	await talk_mark("$")
	check(GameState.items.has("silver_scale"), "은빛 비늘 낚시")
	await talk_mark("4")
	await talk_mark("5")
	await step_on(mark(">"))
	await expect_map("lake_reeds")
	await talk_mark("5")
	check(GameState.items.has("score_sheet"), "갈대 늪 악보")
	await talk_mark("6")
	for m in ["1", "3", "2", "4", "2", "3"]: # D J F K F J
		await step_on(mark(m))
	check(GameState.flag("reeds_gate"), "징검다리 노래")
	await talk_mark("!")
	await step_on(mark(">"))
	await expect_map("lake_dock")
	await talk_mark("3")
	await talk_mark("2")
	await talk_mark("1")
	check(GameState.won("b06") and GameState.tier == 3, "b06 낚시꾼, Silver 승급")
	for i in 3:
		await step_on(mark("<"))
	await expect_map("lake_shore")
	var choir := {"첫 번째": 2, "두 번째": 0, "세 번째": 3, "네 번째": 1}
	answers.merge(choir)
	await talk_mark("3")
	for k in choir:
		answers.erase(k)
	check(Errands.done("frogs"), "의뢰: 개구리 합창단")

	# Gold
	await gate_to("market")
	answers["가짜는"] = 2 # 의뢰: 가짜 레코드
	await talk_mark("6")
	check(Errands.done("record"), "의뢰: 가짜 레코드 감별")
	for m in ["1", "2", "3", "4", "5", "!"]:
		await talk_mark(m)
	check(GameState.items.has("trade_5"), "시장 교환 퀘스트")
	await step_on(Vector2i(12, 3))
	check(field().map_id == "market" and me() == Vector2i(12, 4), "조합 초대장 없이는 들어갈 수 없다")
	await step_on(mark(">"))
	await expect_map("market_warehouse")
	await push(Vector2i(5, 3), Vector2i.DOWN, 1)
	await push(Vector2i(2, 4), Vector2i.UP, 2)
	await push(Vector2i(5, 4), Vector2i.DOWN, 1)
	await push(Vector2i(5, 5), Vector2i.RIGHT, 3)
	await push(Vector2i(9, 3), Vector2i.DOWN, 1)
	await push(Vector2i(9, 4), Vector2i.RIGHT, 1)
	await push(Vector2i(10, 4), Vector2i.DOWN, 1)
	await push(Vector2i(10, 5), Vector2i.RIGHT, 4)
	check(GameState.flag("warehouse_gate"), "창고 상자 퍼즐")
	await talk_mark("$")
	check(GameState.items.has("guild_invite"), "조합 초대장")
	await talk_mark("&")
	await step_on(mark("<"))
	await expect_map("market")
	await step_on(Vector2i(12, 3))
	await expect_map("market_hall")
	await talk_mark("2")
	await talk_mark("1")
	check(GameState.won("b07") and GameState.tier == 4 and GameState.items.has("arena_ticket"), "b07 상인 조합장, Gold 승급, 참가권")
	await step_on(Vector2i(7, 7))
	await expect_map("market")
	await gate_to("town")
	await step_on(Vector2i(22, 4))
	await expect_map("arena")
	await talk_mark("4")
	await talk_mark("1")
	check(GameState.won("b08"), "b08 트기장 챔피언")
	await step_on(Vector2i(7, 9))
	await expect_map("town")

	# Platinum
	await gate_to("snowfield_1")
	await talk_mark("3") # 의뢰: 눈사람 찾기
	await talk_mark("4")
	await talk_mark("1")
	await talk_mark("2")
	check(GameState.flag("snow_pass"), "설원 코코아")
	await talk_mark("!")
	await step_on(mark(">"))
	await expect_map("snowfield_2")
	await talk_mark("2")
	await talk_mark("!")
	check(GameState.items.has("ice_badge"), "얼음 퍼즐: 빙결 배지")
	await talk_mark("?")
	await step_on(mark(">"))
	await expect_map("snow_cave")
	await talk_mark("5")
	await talk_mark("3")
	await talk_mark("!")
	await step_on(mark(">"))
	await expect_map("ice_stage")
	await talk_mark("2")
	await talk_mark("1")
	check(GameState.won("b09") and GameState.tier == 5, "b09 빙결 DJ, Platinum 승급")
	await step_on(mark("<"))
	await expect_map("snow_cave")
	await step_on(mark("<"))
	await expect_map("snowfield_2")
	await step_on(mark("<"))
	await expect_map("snowfield_1")
	await talk_mark("3")
	check(Errands.done("snowman"), "의뢰: 눈사람 찾기")

	# Diamond
	await gate_to("cave_1")
	await talk_mark("4")
	await talk_mark("1")
	await talk_mark("5")
	await talk_mark("2")
	await talk_mark("3")
	var echo := {"1번째 소리": 0, "2번째 소리": 1, "3번째 소리": 1, "4번째 소리": 3, "5번째 소리": 2, "6번째 소리": 0}
	answers.merge(echo)
	await talk_mark("7") # 의뢰: 메아리
	for k in echo:
		answers.erase(k)
	check(Errands.done("echo"), "의뢰: 동굴의 메아리")
	await step_on(mark(">"))
	await expect_map("cave_2")
	await pad_to("5", "2")
	await talk_mark("!")
	await pad_to("6", "1")
	await pad_to("5", "3")
	await pad_to("7", "0")
	await talk_mark("$")
	await step_on(mark(">"))
	await expect_map("cave_3")
	await hit(Vector2i(2, 7), Vector2i(2, 6))
	await hit(Vector2i(5, 1), Vector2i(6, 1))
	await hit(Vector2i(9, 5), Vector2i(9, 6))
	await talk_mark("!")
	await hit(Vector2i(13, 4), Vector2i(13, 5))
	await step_on(mark(">"))
	await expect_map("cave_boss")
	await talk_mark("2")
	await talk_mark("1")
	check(GameState.won("b10") and GameState.tier == 6 and GameState.items.has("tower_pass"), "b10 룰렛 마술사, Diamond 승급")
	await step_on(mark("<"))
	await expect_map("cave_3")
	await hit(Vector2i(13, 4), Vector2i(13, 5))
	await hit(Vector2i(9, 5), Vector2i(9, 6))
	await hit(Vector2i(5, 1), Vector2i(6, 1))
	await step_on(mark("<"))
	await expect_map("cave_2")
	await pad_to("9", "3")
	await pad_to("7", "1")
	await step_on(mark("<"))
	await expect_map("cave_1")
	await talk_mark("2")

	# Master
	await gate_to("tower_1")
	for q in load("res://data/maps/tower_1.gd").QUIZ:
		answers[q[0]] = q[2]
	await talk_mark("1")
	check(GameState.flag("tower1_quiz"), "탑 1층 퀴즈")
	await talk_mark("2")
	await step_on(Vector2i(7, 1))
	await expect_map("tower_2")
	await push(mark("3"), Vector2i.LEFT, 2)
	await push(mark("3") + Vector2i(-2, 0), Vector2i.UP, 2)
	await push(mark("4"), Vector2i.RIGHT, 2)
	await push(mark("4") + Vector2i(2, 0), Vector2i.UP, 2)
	check(GameState.flag("tower2_gate"), "탑 2층 바위 퍼즐")
	await step_on(Vector2i(6, 1))
	await expect_map("tower_3")
	for q in load("res://data/maps/tower_3.gd").EXAM:
		answers[q[0]] = q[2]
	await talk_mark("4") # 의뢰: 고수의 시험
	check(Errands.done("exam"), "의뢰: 고수의 시험")
	await talk_mark("3")
	await talk_mark("1")
	await talk_mark("2")
	await step_on(Vector2i(6, 1))
	await expect_map("tower_4")
	await talk_mark("1")
	await pad_to("5", "2")
	await talk_mark("3")
	await step_on(Vector2i(7, 1))
	await expect_map("tower_5")
	await walk("ulllururrdrdrrulurullllll")
	check(GameState.flag("tower5_gate"), "콤보 계단 25칸")
	await walk("rrruu") # 길찾기는 밟는 칸(노트)을 피하므로 직접 걸어 나간다
	await talk_mark("$")
	await talk_mark("!")
	await step_on(Vector2i(7, 1))
	await expect_map("tower_top")
	await talk_mark("2")
	await talk_mark("1")
	check(GameState.won("b11") and GameState.tier == 7 and GameState.items.has("scarlet_key"), "b11 탑 관리자, Master 승급")

	# Grand Master
	await gate_to("castle_gate")
	await talk_mark("2") # 의뢰: 메이드의 리본
	await step_on(mark("3"))
	await talk_mark("1")
	await talk_mark("!")
	await talk_mark("?")
	await step_on(Vector2i(8, 1))
	await expect_map("castle_hall")
	await step_on(mark("7"))
	await talk_mark("3")
	await talk_mark("5")
	check(GameState.flag("hall_open"), "성 홀 레버 퍼즐")
	await talk_mark("6")
	await step_on(Vector2i(8, 1))
	await expect_map("castle_gallery")
	await step_on(mark("9"))
	for m in ["1", "2", "3", "4", "8"]:
		await talk_mark(m)
	await push(mark("5"), Vector2i.RIGHT, 6)
	check(GameState.flag("gallery_open"), "회랑 발판")
	await talk_mark("7")
	await step_on(Vector2i(10, 1))
	await expect_map("castle_library")
	for m in ["1", "2", "3"]:
		await talk_mark(m)
	check(GameState.flag("library_gate"), "서고 책장 퍼즐")
	await talk_mark("6")
	await talk_mark("!")
	await step_on(Vector2i(7, 1))
	await expect_map("throne")
	_close_credits()
	await goto(mark("!") + Vector2i.DOWN)
	field().player.step(Vector2i.UP) # 최종전 트리거. 엔딩 뒤 타이틀로 가므로 idle()을 쓰지 않는다
	while not is_instance_valid(get_tree().current_scene) or get_tree().current_scene.scene_file_path != Game.TITLE_SCENE:
		await get_tree().process_frame
	check(GameState.won("b12") and GameState.tier == 8 and GameState.flag("cleared"), "b12 REMILIA, 엔딩")
	var won := 0
	for id in Battles.ALL:
		won += 1 if GameState.won(id) else 0
	check(won == 11 and not GameState.won("b01"), "이긴 전투 11판 + 프롤로그 강제 패배 = 12판")
	# 이 테스트는 마을 미니게임(느긋한 판정, 콤보 부스터)과 룰렛(랜덤)을 건너뛴다
	var expected := ["tough", "mirror", "fade", "fast", "heal", "onelife"]
	var missing := expected.filter(func(o): return not GameState.options_owned.has(o))
	check(missing.is_empty(), "상자/보상 옵션 6개 모음 (빠진 것: %s)" % [missing])
	print("포인트 %d P" % GameState.points)

	# 세이브/로드
	var saved_points := GameState.points
	GameState.reset()
	await Game.continue_game()
	await idle()
	check(field().map_id == "throne" and GameState.flag("cleared") and GameState.points == saved_points and GameState.tier == 8, "클리어 세이브 이어하기")

	# 클리어 뒤: 걸어서 성을 나가 우편과 아기 사자 보상을 받는다
	check(MapScript.cubs_found() == MapScript.CUBS.size() and MapScript.mail_done() == MapScript.MAIL.size(), "아기 사자 %d마리, 편지 %d통" % [MapScript.cubs_found(), MapScript.mail_done()])
	for m in ["castle_library", "castle_gallery", "castle_hall", "castle_gate"]:
		await step_on(mark("<"))
		await expect_map(m)
	await talk_mark("2")
	check(Errands.done("ribbon") and Errands.done_count() == Errands.ALL.size(), "지역 의뢰 %d / %d" % [Errands.done_count(), Errands.ALL.size()])
	await gate_to("town")
	var before := GameState.points
	await talk_mark("0")
	check(GameState.flag("mail_reward") and GameState.points == before + 200 and not GameState.items.has("letters"), "우편 배달 보상 200 P")
	await step_on(Vector2i(4, 4))
	await expect_map("lion_house")
	before = GameState.points
	for a in field().actors.get_children():
		if a is Actor and a.data.get("id", "") == "cub":
			await talk(a.cell)
			break
	check(GameState.flag("cubs_all") and GameState.points == before + 9 * 60 + 300, "아기 사자 9마리 보상")


## stand 칸에서 crystal 수정을 친다
func hit(stand: Vector2i, crystal: Vector2i) -> void:
	await goto(stand)
	field().player.facing = crystal - stand
	var a := field().actor_at(crystal)
	if a == null or a.kind != "crystal":
		check(false, "%s: %s에 수정이 없다" % [field().map_id, crystal])
		return
	await Game.run_event(a.on_interact)
	await idle()


## 래더 게이트 대신 룰렛 발판: 목적지를 고정하고 밟는다
func pad_to(pad_mark: String, target_mark: String) -> void:
	for a in field().actors_at(mark(pad_mark)):
		if a.kind == "pad":
			a.data["targets"] = [mark(target_mark)]
	var before := field().map_id
	await step_on(mark(pad_mark))
	check(me() == mark(target_mark), "%s: 발판 %s → %s" % [before, pad_mark, target_mark])


## 엔딩 크레딧이 뜨면 바로 닫는다
func _close_credits() -> void:
	while true:
		for n in get_tree().root.get_children():
			if n.has_signal("closed") and n.scene_file_path.ends_with("credits.tscn"):
				n.closed.emit()
				return
		await get_tree().process_frame
