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
		await say("dealer", ["스칼렛 성까지 뚫은 그랜드 마스터 {player} 납시오! 단골 기념으로 오늘 룰렛도 잘 돌아갈 걸?"])
	elif GameState.won("b08"):
		await say("dealer", ["트기장 새 챔피언이 우리 가게 단골이라니, 장사할 맛 나네! 뭐 보러 왔어?"])
	else:
		await say("dealer", ["어서 와! 룰렛 돌리러 왔어, 아니면 마을 한정 스킨 보러 왔어?"])
	if GameState.options_owned.size() >= 9:
		await say("dealer", ["이야, 옵션을 전부 모았네! 스킨 샵에서 새 옷이나 노트도 구경해 봐."])
	var pick := await ask("dealer", "어느 쪽을 볼래?", ["옵션 룰렛 돌리기 (100 P)", "사돌 마을 스킨 샵 보기", "다음에 올게"])
	if pick == 0:
		await open_screen("res://scenes/shop/roulette.tscn")
		await say("dealer", ["뽑은 옵션은 X 메뉴 > 옵션 장착에서 두 개까지 낄 수 있어!"])
	elif pick == 1:
		await open_skin_shop("town")
		await say("dealer", ["스킨은 X 메뉴 > 스킨 장착에서 언제든 갈아입을 수 있어. 또 놀러 와!"])


func bgm() -> String:
	return "town"
