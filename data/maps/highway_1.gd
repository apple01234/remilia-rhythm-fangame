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
		"차에 부딪히면 진입 지점으로 돌아갑니다. 차선을 하나씩 건너세요.",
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
		await say("driver", ["래더 열리고 나니 다들 차를 세워 놓고 한 판씩 하더라. 덕분에 길이 다 뚫렸어."])
		return
	if GameState.won("b04"):
		await say("driver", ["렉카 기사를 이겼다고? 어쩐지 오늘따라 차고가 조용하더라."])
		return
	await say("driver", [
		"래더 닫힌 날에 고철 실은 트럭들이 줄줄이 지나갔어. 그중 한 대에서 블랙박스가 떨어졌지.",
		"세 조각으로 깨졌는데, 하나는 여기 있고 둘은 북쪽 휴게소에 있어. 맞추면 영상이 나올 거야.",
		"맨 끝 차고에 렉카 기사가 있어. 그 양반이 ‘터보 오버드라이브’를 켜면 빨라져. 그때 받아치면 상대 체력도 더 깎여.",
	])
