extends MapScript
## 룰렛 상점: 100 P로 룰렛 옵션 뽑기


func layout() -> Array:
	return [
		"wwwwwwwww",
		"wnnn1nnnw",
		"wFFFFFFFw",
		"wF2FFF3Fw",
		"wFFFFFFFw",
		"wFFF@FFFw",
		"wwwwDwwww",
	]


func base_tile() -> String:
	return "F"


func title() -> String:
	return "룰렛 상점"


func setup() -> void:
	person("dealer", at("1"), talk_dealer)
	sign_post(at("2"), ["옵션 안내판", "이로운 옵션: 느긋한 판정, 강철 체력, 콤보 부스터, 회복 리듬", "위험 옵션(이기면 포인트 배율): 미러, 랜덤, 페이드 인, 고속, 원라이프"])
	sign_post(at("3"), ["\"룰렛은 거짓말을 하지 않는다\" - 상점 주인"])
	door(Vector2i(4, 6), "town", "}", Vector2i.DOWN)


func talk_dealer() -> void:
	await say("dealer", ["어서 오세요, 룰렛 상점입니다!", "한 번에 100 P. 아직 없는 옵션이 하나 나와요."])
	await open_screen("res://scenes/shop/roulette.tscn")
	await say("dealer", ["옵션은 메뉴(X) > 옵션 장착에서 두 개까지 낄 수 있어요. 또 오세요!"])


func bgm() -> String:
	return "town"
