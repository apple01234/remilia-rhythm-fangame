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
	if GameState.won("b04"):
		await say("driver", ["렉카 기사를 정면 승부로 이겼다고? 오늘 도로는 좀 조용해지겠는데!"])
		return
	await say("driver", [
		"여기가 그 유명한 교통사고 도로야. 요즘 조용할 날이 없다니까.",
		"블랙박스 조각 세 개만 모으면 그날 영상이 켜진대.",
		"렉카 기사가 고속도로 끝에서 사고 난 도전자들을 다 끌고 간다더라.",
	])
