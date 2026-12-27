extends MapScript
## 구릿빛 고속도로 1 (Bronze 지역 1): 차를 피해 길을 건넌다. 부딪히면 들어온 곳으로 돌아간다


func layout() -> Array:
	return [
		"TTTTTTTTTTT>TTTTTTTTTTTT",
		"T....,....=}=.....!....T",
		"T..1......===....,.....T",
		"|||||||||||A||||||||||||",
		"AAAAAAAAAAAAAAAAAAAAAAAA",
		"------------------------",
		"AAAAAAAAAAAAAAAAAAAAAAAA",
		"AAAAAAAAAAAAAAAAAAAAAAAA",
		"-------------------2----",
		"AAAAAAAAAAAAAAAAAAAAAAAA",
		"|||||||||||A||||||||||||",
		"T..%......===..;.......T",
		"T..+...................T",
		"TTTTTTTTTTTTTTTTTTTTTTTT",
	]


func base_tile() -> String:
	return "A"


func title() -> String:
	return "구릿빛 고속도로 (Bronze)"


func bgm() -> String:
	return "highway"


func setup() -> void:
	exit_to(at(">"), Vector2i.UP, "highway_2", "{")
	place_gate()
	person("driver", at("1"), talk_driver)
	spawn("sign", at(";"), {"on_interact": read_sign})
	chest(at("!"), "hw1_chest", {"points": 70})
	blackbox_chip(at("2"), "hw1_chip")
	var w := 23
	for x in [0, 8, 16]:
		car(Vector2i(x, 4), Vector2i.RIGHT, 0, w, 0.3, Color(0.85, 0.45, 0.2))
	for x in [3, 11, 19]:
		car(Vector2i(x, 6), Vector2i.LEFT, 0, w, 0.4, Color(0.3, 0.5, 0.9))
	for x in [5, 13, 21]:
		car(Vector2i(x, 7), Vector2i.RIGHT, 0, w, 0.25, Color(0.9, 0.85, 0.3))
	for x in [1, 9, 17]:
		car(Vector2i(x, 9), Vector2i.LEFT, 0, w, 0.35, Color(0.6, 0.3, 0.7))


func on_enter() -> void:
	if Dialogue.auto_advance or Game.debug_auto_win:
		return
	if not has_item("blackbox") and not flag("hw1_chip"):
		Dialogue.toast("이 도로 중앙분리대 동쪽에 블랙박스 조각이 떨어져 있다! (%d/3)" % GameState.items.get("blackbox_chip", 0))


func read_sign() -> void:
	var lines := [
		"교통사고 다발 구간",
		"차에 부딪히면 들어온 곳으로 돌아갑니다. 오가는 차선을 번갈아 읽는 감각이 바로 데님(Denim) 패턴의 기본!",
	]
	if has_item("blackbox") or GameState.won("b04"):
		lines.append("블랙박스 복원 완료! 북쪽 톨게이트 너머 렉카 차고로 향하자.")
	else:
		var chips: int = GameState.items.get("blackbox_chip", 0)
		var hint := "이 도로 중앙분리대 오른쪽(동쪽)에 1개가 떨어져 있다." if not flag("hw1_chip") else "이 구간의 조각은 챙겼다! 북쪽 휴게소 구간을 살피자."
		lines.append("※ 블랙박스 조각 현황: %d / 3  (%s)" % [chips, hint])
	await narrate(lines)


func talk_driver() -> void:
	if GameState.won("b12"):
		await say("driver", ["래더가 다시 열리고 나니까 고속도로 사고가 확 줄었어! 다들 웃으면서 건너더라."])
		return
	if GameState.won("b04"):
		await say("driver", ["렉카 기사를 정면 승부로 이겼다고? 오늘 도로는 좀 조용해지겠는데!"])
		return
	await say("driver", [
		"여기가 그 유명한 교통사고 도로야. 래더 매치장이 닫히고 고물 트럭들이 잔해를 실어 나르다가 블랙박스가 깨져 조각이 도로에 흩어졌대.",
		"블랙박스 조각 세 개만 모으면 그날 영상이 켜진다더라. 여기 1개, 북쪽 휴게소에 2개 떨어져 있어.",
		"렉카 기사가 고속도로 끝에서 기다려. '터보 오버드라이브' 가속 구간은 빠르지만 보스 돌파력도 확 커지니 맞받아쳐 봐!",
	])
