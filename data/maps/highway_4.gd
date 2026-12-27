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
	stamp_driver("1", "hw4_stamp_a", ["도장? 줄 수는 있는데... 먼저 내 얘기 좀 들어 봐.", "어제 래더에서 REMILIA랑 붙었거든. 3초 만에 교통사고.", "근데 이상하게 기분은 좋더라. 진짜 잘 치는 사람을 눈앞에서 봤으니까."])
	stamp_driver("2", "hw4_stamp_b", ["여기 차선은 위아래로 차가 반대로 달려. 한 줄씩 건너.", "도장은 여기 있어. 조심해서 다녀!"])
	stamp_driver("3", "hw4_stamp_c", ["톨게이트 앞까지 왔으면서 도장이 없다고? 하하, 나도 그랬어.", "자, 마지막 도장. 렉카 기사는 이 위에 있어."])
	var clerk := person("rest_clerk", at("5"), talk_clerk)
	if flag("mail_got") and not flag("mail_rest_clerk"):
		clerk.data["mark"] = "★"
	sign_post(at(";"), ["구릿빛 톨게이트", "\"통행 도장 3개 = 통과\"", "\"차에 치이면 남쪽 입구로 돌아갑니다\""])
	person("driver", at("6"), talk_entrance_driver, Vector2i.RIGHT)
	cub(at("!"), "highway", ["빵빵 소리에 놀라서 도망쳤는데... 여기가 어디야?"])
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
			"편지요? 마을 우체부 아저씨가... 아, 동생이 보냈네요!",
			"\"누나, 나 트기장 예선 통과했어!\" ...세상에. 고마워요, 정말로.",
		])
		give_points(50)
		await narrate(["편지를 전했다. (%d / %d)" % [mail_done(), MAIL.size()]])
		return
	if GameState.won("b12"):
		await say("rest_clerk", ["래더가 다시 열려서 동생도 트기장에서 신나게 치고 있대요! 고마워요, {player}님!"])
	elif GameState.won("b04"):
		await say("rest_clerk", ["렉카 기사님을 이기셨다니 대단해요! 이제 차단기도 활짝 열려 있답니다."])
	elif flag("hw4_toll"):
		await say("rest_clerk", ["차단기가 열렸으니 북쪽 렉카 차고로 바로 가실 수 있어요! '터보 오버드라이브' 급가속, 조심하세요!"])
	else:
		await say("rest_clerk", [
			"톨게이트를 지나려면 통행 도장 세 개가 필요해요.",
			"도장은 차선 사이 쉼터와 이쪽 끝에 있는 운전자분들이 갖고 있어요.",
		])


func talk_entrance_driver() -> void:
	if GameState.won("b12"):
		await say("driver", ["이제 고속도로 건너는 게 산책 같지 않아? 그랜드 마스터한테 이 정도 박자는 껌이겠네!"])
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
		"위아래 차선이 엇갈려 달리는 박자 — 양손 번갈아 치는 데님(Denim) 패턴이라고 생각하면 쉬워!",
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
