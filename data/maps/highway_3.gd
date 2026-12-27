extends MapScript
## 렉카 차고: Bronze 승급전 b04 렉카 기사


func layout() -> Array:
	return [
		"TTTTTTTTTTTTTTTTTTT",
		"T.....,...........T",
		"T..AAAAAAAAAAAAA..T",
		"T..AAAAAA1AAAAAA..T",
		"T..AAAAAAAAAAAAA..T",
		"T..A2AAAAAAAAAAA..T",
		"T..AAAAAAAAAAAAA.;T",
		"T........=........T",
		"T........{........T",
		"TTTTTTTTT<TTTTTTTTT",
	]


func title() -> String:
	return "렉카 차고"


func bgm() -> String:
	return "highway"


func setup() -> void:
	exit_to(at("<"), Vector2i.DOWN, "highway_4", "}")
	person("wrecker", at("1"), talk_wrecker, Vector2i.DOWN, not GameState.won("b04"))
	chest(at("2"), "hw3_chest", {"points": 90})
	sign_post(at(";"), ["렉카 차고", "\"사고 난 도전자 견인합니다. 24시간 영업\""])
	if GameState.won("b04"):
		place_boss_gate()


func talk_wrecker() -> void:
	if GameState.won("b12"):
		await say("wrecker", [
			"오, 그랜드 마스터 {player}! 결국 그 블랙박스 들고 성 꼭대기까지 뚫었구먼.",
			"래더가 다시 열려서 이제 사고 난 도전자 대신 우승자들만 줄 서겠어. 멋지다!",
		])
		return
	if GameState.won("b04"):
		await say("wrecker", ["사돌이가 널 찾던데? 마을에 한번 가 봐.", "...그리고 그 블랙박스, 끝까지 잘 간직해."])
		return
	if not has_item("blackbox"):
		await say("wrecker", ["또 사고 난 도전자냐? 견인해 줄까?", "...아니라고? 그럼 고속도로에서 블랙박스 조각 3개부터 챙겨 와. 여기 사고는 전부 블랙박스로 판정하거든."])
		return
	await say("wrecker", [
		"고속도로에 흩어진 블랙박스를 기어이 맞춰 왔군. 영상 봤어?",
		"나도 수백 번 봤지. 매치장 무너질 때 끌려 내려온 도전자들 기록을.",
		"이상하게도 저 영상을 본 녀석들 중에선... 포기 안 하고 다시 올라가는 애들이 있더라고.",
		"Bronze 승급전이다. 양손 번갈아 치는 데님과 '터보 오버드라이브' 가속, 밀리면 바로 견인이야!",
	])
	if await ask("wrecker", "승급전을 시작할까?", ["시작!", "준비하고 올게요"]) != 0:
		return
	if not await battle("b04"):
		return
	set_tier(2)
	await say("wrecker", [
		"칫, 풀 액셀을 밟았는데도 꿈쩍 안 하네. 내 구역을 뚫은 건 인정해 주지.",
		"길바닥 소문 하나만 전해 줄까? 입구가 닫히기 전엔 위쪽 래더 분위기가 꽤 험악했대.",
		"정확히 무슨 일이 있었는진 고속도로 바닥에선 아무도 모르지만... 그 블랙박스를 들고 올라가면 언젠가 답이 보이겠지.",
		"아, 사돌이가 널 찾더라. 마을 광장에 가 봐.",
	])
	open_boss_gate()
	unmark("wrecker")
