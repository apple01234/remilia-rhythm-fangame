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
	if GameState.won("b12"):
		await say("dealer", ["어이, {player}! 그랜드 마스터도 룰렛 돌릴 땐 눈 감고 돌리나?"])
	elif GameState.won("b08"):
		await say("dealer", ["우리 가게 단골이 트기장 챔피언이라니! 잠깐, 저기 간판 옆에 서 볼래?"])
	else:
		await say("dealer", ["어서 와! 오늘은 룰렛 한 번? 아니면 마을 한정 스킨부터 볼래?"])
	if GameState.options_owned.size() >= 9:
		await say("dealer", ["잠깐, 넌 옵션 다 모았잖아. 오늘은 옷이랑 노트부터 보는 게 어때?"])
	var pick := await ask("dealer", "어느 쪽을 볼래?", ["옵션 룰렛 돌리기 (100 P)", "사돌 마을 스킨 샵 보기", "다음에 올게"])
	if pick == 0:
		await open_screen("res://scenes/shop/roulette.tscn")
		await say("dealer", ["뽑은 옵션은 X 메뉴 > 옵션 장착에서 두 개까지 낄 수 있어!"])
	elif pick == 1:
		await open_skin_shop("town")
		await say("dealer", ["스킨은 X 메뉴 > 스킨 장착에서 언제든 갈아입을 수 있어. 또 놀러 와!"])


func bgm() -> String:
	return "town"
