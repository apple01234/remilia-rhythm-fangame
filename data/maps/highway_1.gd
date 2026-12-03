extends MapScript
## 구릿빛 고속도로 1 (Bronze 지역 1): 차를 피해 길을 건넌다. 부딪히면 들어온 곳으로 돌아간다


func layout() -> Array:
	return [
		"TTTTTTTTTTT>TTTTTTTTTTTT",
		"T....,4...=}=.....!....T",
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
		"T..+................3..T",
		"TTTTTTTTTTTTTTTTTTTTTTTT",
	]


func base_tile() -> String:
	return "A"


func title() -> String:
	return "구릿빛 고속도로 (Bronze)"


func bgm() -> String:
	return "highway"


func setup() -> void:
	person("inspector", at("3"), talk_inspector, Vector2i.DOWN, not Errands.done("witness"))
	clue_npc("witness", at("4"), "witness", "witness_a", [
		"어젯밤 사고? 봤지. 졸려서 시계를 봤거든. 새벽 3시쯤이었어.",
		"그 시간에 이 도로를 달리는 건 래더 연습하고 집에 가는 사람들뿐이야.",
	], ["이 길은 밤에도 차가 많아. 다들 래더 끝나고 집에 가는 거지."])
	exit_to(at(">"), Vector2i.UP, "highway_2", "{")
	place_gate()
	person("driver", at("1"), talk_driver)
	sign_post(at(";"), ["교통사고 다발 구간", "차에 부딪히면 들어온 곳으로 돌아갑니다. 서두르지 말고 틈을 보세요."])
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


func talk_driver() -> void:
	await say("driver", [
		"여기가 그 유명한 교통사고 도로야. 레엄령 이후로 사고가 끊이질 않아.",
		"블랙박스 조각이 이 근처에 흩어져 있대. 세 개를 모으면 영상을 볼 수 있다던데.",
		"렉카 기사가 고속도로 끝에서 사고 난 도전자를 다 끌고 간다더라.",
	])


## 의뢰: 목격자 진술 (고속도로 1, 2, 4의 목격자에게 듣고 조사관 질문에 답한다)
func talk_inspector() -> void:
	if Errands.done("witness"):
		await say("inspector", ["사고 보고서는 잘 정리했네. 트럭 기사도 스피커를 찾아갔고."])
		return
	if not Errands.started("witness"):
		await say("inspector", [
			"사고 조사관이네. 어젯밤 이 근처에서 트럭 짐칸의 물건이 떨어지는 사고가 났어.",
			"다친 사람은 없는데, 진술이 엇갈려서 보고서를 못 쓰고 있지.",
			"목격자가 셋 있어. 이 도로 북쪽, 다음 구간 남쪽 끝, 그리고 톨게이트 너머.",
			"이야기를 듣고 오면 내가 몇 가지 물어보겠네. 정확히 기억해 오게.",
		])
		await start_errand("witness")
	var heard := 0
	for f in ["witness_a", "witness_b", "witness_c"]:
		heard += 1 if flag(f) else 0
	if heard < 3:
		await say("inspector", ["아직 목격자 %d명 이야기만 들었군. 셋 다 듣고 오게." % heard])
		return
	await say("inspector", ["좋아, 확인해 보지."])
	var picks := []
	picks.append(await ask("inspector", "사고는 몇 시쯤 났나?", ["자정", "새벽 3시", "아침 7시"]))
	picks.append(await ask("inspector", "트럭은 무슨 색이었나?", ["파란색", "빨간색", "흰색"]))
	picks.append(await ask("inspector", "짐칸에서 떨어진 물건은?", ["드럼 세트", "키보드", "스피커"]))
	if picks != [1, 0, 2]:
		await say("inspector", ["음... 진술과 다르군. 다시 들어 보고 오게."])
		return
	unmark("inspector")
	await say("inspector", ["새벽 3시, 파란 트럭, 스피커. 완벽해.", "덕분에 보고서를 쓸 수 있겠어. 사례는 받아 두게."])
	await finish_errand("witness", 200)
