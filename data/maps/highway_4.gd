extends MapScript
## 구릿빛 고속도로 톨게이트: 운전자 세 명에게 통행 도장을 받아야 톨게이트가 열린다


func layout() -> Array:
	return [
		"TTTTTTTTTTT>TTTTTTTTTTTT",
		"T..........}.........!.T",
		"||||||||||K?K|||||||||||",
		"T....n..5..=.;.....3...T",
		"|||A|||||||A||||||||A|||",
		"AAAAAAAAAAAAAAAAAAAAAAAA",
		"AAAAAAAAAAAAAAAAAAAAAAAA",
		"------------------------",
		"AAAAAAAAAAAAAAAAAAAAAAAA",
		"||A|||||||||||||||||A|||",
		"T...1..n.....n..2......T",
		"||A|||||||||A|||||||A|||",
		"AAAAAAAAAAAAAAAAAAAAAAAA",
		"AAAAAAAAAAAAAAAAAAAAAAAA",
		"------------------------",
		"AAAAAAAAAAAAAAAAAAAAAAAA",
		"|||||||||||A||||||||||||",
		"T....6.....{...........T",
		"TTTTTTTTTTT<TTTTTTTTTTTT",
	]


func base_tile() -> String:
	return "A"


func title() -> String:
	return "구릿빛 톨게이트"


func bgm() -> String:
	return "highway"


func setup() -> void:
	exit_to(at("<"), Vector2i.DOWN, "highway_2", "}")
	exit_to(at(">"), Vector2i.UP, "highway_3", "{")
	var toll := gate(at("?"), "hw4_toll")
	toll.on_interact = open_toll
	stamp_driver("1", "hw4_stamp_a", ["도장? 잠깐, 이 얘기만 듣고 가.", "나 래더 닫히기 전에 레밀리아랑 붙어 봤어. 딱 3초 만에 교통사고.", "근데 기분은 좋더라. 그렇게 치는 걸 바로 옆에서 봤잖아."])
	stamp_driver("2", "hw4_stamp_b", ["여기 차선은 위아래로 차가 반대로 달려. 한 줄씩 건너.", "도장은 여기 있어. 조심해서 다녀!"])
	stamp_driver("3", "hw4_stamp_c", ["여기까지 와 놓고 도장이 모자라? 나도 그랬는데.", "자, 내 도장. 차고는 저 위야."])
	var clerk := person("rest_clerk", at("5"), talk_clerk)
	if flag("mail_got") and not flag("mail_rest_clerk"):
		clerk.data["mark"] = "★"
	sign_post(at(";"), ["구릿빛 톨게이트", "\"통행 도장 3개 = 통과\"", "\"차에 치이면 남쪽 입구로 돌아갑니다\""])
	person("driver", at("6"), talk_entrance_driver, Vector2i.RIGHT)
	cub(at("!"), "highway", ["빵빵 소리가 나서 막 뛰었어. 여기가 어디야?"])
	var w := 23
	for x in [1, 9, 17]:
		car(Vector2i(x, 5), Vector2i.RIGHT, 0, w, 0.27, Color(0.85, 0.2, 0.2))
	for x in [5, 13, 21]:
		car(Vector2i(x, 6), Vector2i.LEFT, 0, w, 0.31, Color(0.2, 0.7, 0.5))
	for x in [3, 11, 19]:
		car(Vector2i(x, 8), Vector2i.RIGHT, 0, w, 0.23, Color(0.95, 0.6, 0.1))
	for x in [0, 8, 16]:
		car(Vector2i(x, 12), Vector2i.LEFT, 0, w, 0.29, Color(0.4, 0.4, 0.9))
	for x in [6, 14, 22]:
		car(Vector2i(x, 13), Vector2i.RIGHT, 0, w, 0.25, Color(0.9, 0.9, 0.9))
	for x in [2, 10, 18]:
		car(Vector2i(x, 15), Vector2i.LEFT, 0, w, 0.21, Color(0.7, 0.3, 0.8))


func talk_clerk() -> void:
	if flag("mail_got") and not flag("mail_rest_clerk"):
		set_flag("mail_rest_clerk")
		unmark("rest_clerk")
		await say("rest_clerk", [
			"저한테 편지가 왔어요? 어머, 동생 글씨네.",
			"“누나, 나 트기장 예선 통과했어!” 어머, 얘가 결국 해냈네요. 정말 고맙습니다.",
		])
		give_points(50)
		await narrate(["편지를 전했다. (%d / %d)" % [mail_done(), MAIL.size()]])
		return
	if GameState.won("b12"):
		await say("rest_clerk", ["{player} 님, 동생이 이젠 트기장에서 친대요. 저도 다음 일요일엔 좀 보러 가려고요."])
	elif GameState.won("b04"):
		await say("rest_clerk", ["렉카 기사님한테 이기셨다면서요? 오늘은 차단기 앞에서 기다리실 일 없겠네요."])
	elif flag("hw4_toll"):
		await say("rest_clerk", ["차단기 올렸어요. 북쪽이 렉카 차고예요. 기사님이 ‘터보 오버드라이브’ 켜시면 확 빨라지니까 조심하세요."])
	else:
		await say("rest_clerk", [
			"톨게이트를 지나려면 통행 도장 세 개가 필요해요.",
			"도장은 차선 사이 쉼터와 이쪽 끝에 있는 운전자분들이 갖고 있어요.",
		])


func talk_entrance_driver() -> void:
	if GameState.won("b12"):
		await say("driver", ["그랜드 마스터도 길 건널 땐 양쪽 다 봐야 돼. 여기 차들, 박자 안 맞춰 주거든."])
		return
	if not has_item("blackbox") and not GameState.won("b04"):
		var chips: int = GameState.items.get("blackbox_chip", 0)
		var where := "고속도로 1구간 중앙분리대" if not flag("hw1_chip") else "휴게소(2구간) 주변"
		await say("driver", [
			"잠깐! 톨게이트 건너기 전에 블랙박스 다 모았어? (현재 조각 %d / 3)" % chips,
			"블랙박스 없이는 북쪽 렉카 기사가 상대를 안 해 줘. %s에 빠진 조각이 남아 있을 거야!" % where,
		])
		return
	await say("driver", [
		"톨게이트가 생긴 뒤로 렉카 기사를 만나기가 더 힘들어졌어.",
		"위아래 차가 서로 반대로 가거든. 한 줄 건너고, 반대쪽 보고, 또 한 줄. 급하게 뛰지 마.",
	])


func stamp_driver(m: String, flag_id: String, lines: Array) -> void:
	var ref := [] # 람다는 만들 때의 값을 잡으므로 배열로 넘긴다
	ref.append(person("driver", at(m), func():
		if flag(flag_id):
			await say("driver", ["도장은 이미 줬어. 톨게이트로 가 봐!"])
			return
		await say("driver", lines)
		set_flag(flag_id)
		ref[0].data["mark"] = false
		ref[0].queue_redraw()
		give_item("stamp")
		await narrate(["통행 도장 %d / 3" % GameState.items.get("stamp", 0)])
	, Vector2i.DOWN, not flag(flag_id)))


func open_toll() -> void:
	if flag("hw4_toll"):
		return
	if GameState.items.get("stamp", 0) < 3:
		await narrate(["톨게이트 차단기가 내려와 있다.", "\"통행 도장 3개를 보여 주세요\" (지금 %d개)" % GameState.items.get("stamp", 0)])
		return
	take_item("stamp", 3)
	set_flag("hw4_toll")
	_redraw_all()
	await narrate(["도장 세 개를 보여 주자 차단기가 올라갔다."])
