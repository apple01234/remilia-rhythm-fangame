extends MapScript
## 구릿빛 고속도로 2: 휴게소와 블랙박스 조각 두 개


func layout() -> Array:
	return [
		"TTTTTTTTTTT>TTTTTTTTTTTT",
		"T.........=}=.......!..T",
		"|||||||||||A||||||||||||",
		"AAAAAAAAAAAAAAAAAAAAAAAA",
		"AAAAAAAAAAAAAAAAAAAAAAAA",
		"------------------------",
		"AAAAAAAAAAAAAAAAAAAAAAAA",
		"|||||||||||A||||||||||||",
		"T.WWWW;....=....1......T",
		"T.WWWW.n...=..n....2...T",
		"|||||||||||A||||||||||||",
		"AAAAAAAAAAAAAAAAAAAAAAAA",
		"---3--------------------",
		"AAAAAAAAAAAAAAAAAAAAAAAA",
		"|||||||||||A||||||||||||",
		"T.........={=..........T",
		"TTTTTTTTTTT<TTTTTTTTTTTT",
	]


func base_tile() -> String:
	return "A"


func title() -> String:
	return "구릿빛 고속도로 휴게소"


func bgm() -> String:
	return "highway"


func setup() -> void:
	exit_to(at("<"), Vector2i.DOWN, "highway_1", "}")
	exit_to(at(">"), Vector2i.UP, "highway_4", "{")
	person("driver", at("1"), talk_driver)
	sign_post(at(";"), ["구릿빛 휴게소", "\"졸리면 한숨 자고 가세요. 졸음운전도 졸음 래더도 금물!\""])
	chest(at("!"), "hw2_chest", {"points": 70})
	blackbox_chip(at("2"), "hw2_chip_a")
	blackbox_chip(at("3"), "hw2_chip_b")
	var w := 23
	for x in [2, 10, 18]:
		car(Vector2i(x, 3), Vector2i.RIGHT, 0, w, 0.28, Color(0.85, 0.2, 0.2))
	for x in [6, 14, 22]:
		car(Vector2i(x, 4), Vector2i.LEFT, 0, w, 0.33, Color(0.2, 0.7, 0.5))
	for x in [0, 7, 15]:
		car(Vector2i(x, 6), Vector2i.RIGHT, 0, w, 0.22, Color(0.95, 0.6, 0.1))
	for x in [4, 12, 20]:
		car(Vector2i(x, 11), Vector2i.LEFT, 0, w, 0.3, Color(0.4, 0.4, 0.9))
	for x in [1, 9, 17]:
		car(Vector2i(x, 13), Vector2i.RIGHT, 0, w, 0.26, Color(0.9, 0.9, 0.9))


func on_enter() -> void:
	if Dialogue.auto_advance or Game.debug_auto_win:
		return
	if has_item("blackbox"):
		return
	var rem := (0 if flag("hw2_chip_a") else 1) + (0 if flag("hw2_chip_b") else 1)
	if rem > 0:
		Dialogue.toast("휴게소 주변에 블랙박스 조각 %d개가 남아 있다! (보유 %d/3)" % [rem, GameState.items.get("blackbox_chip", 0)])


func talk_driver() -> void:
	if GameState.won("b12"):
		await say("driver", ["그 블랙박스 들고 성까지 갔다 왔어? 앉아 봐. 커피는 내가 살 테니까 얘기 좀 해 줘."])
		return
	if has_item("blackbox"):
		await say("driver", ["다 맞췄네. 북쪽 톨게이트 지나면 렉카 차고야.", "사고 난 차만 끌고 가는 줄 알았지? 그 양반, 영상 하나는 기가 막히게 잘 봐."])
	else:
		await say("driver", [
			"트럭이 여기서 급정거했거든. 조각 하나는 휴게소 옆에, 하나는 아래쪽 차선 사이에 떨어졌어.",
			"지금 %d개네. 세 개 다 챙겨서 톨게이트로 가." % GameState.items.get("blackbox_chip", 0),
		])
