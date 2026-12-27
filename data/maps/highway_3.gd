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
	if GameState.won("b04"):
		await say("wrecker", ["사돌이가 널 찾던데? 마을에 한번 가 봐.", "...그리고 그 블랙박스, 잘 간직해."])
		return
	if not has_item("blackbox"):
		await say("wrecker", ["또 사고 난 도전자냐? 견인해 줄까?", "...아니라고? 그럼 블랙박스부터 챙겨 와. 여기 사고는 전부 블랙박스로 판정하거든."])
		return
	await say("wrecker", [
		"블랙박스를 모았군. 영상 봤어?",
		"나도 수백 번 봤지. REMILIA한테 치인 도전자들 영상.",
		"이상하게도 다들 지고 나서... 다시 래더에 오더라고.",
		"Bronze 승급전이다. 밀리면 바로 견인이야. 액셀 밟을 준비 됐지?",
	])
	if await ask("wrecker", "승급전을 시작할까?", ["시작!", "준비하고 올게요"]) != 0:
		return
	if not await battle("b04"):
		return
	set_tier(2)
	await say("wrecker", [
		"칫, 꿈쩍도 안 하네. 내 구역을 뚫은 건 인정해 주지.",
		"소문 하나 알려 줄까? 길이 막히기 전엔 래더에서 매일 싸움이 났대.",
		"이기면 상대를 비웃고, 지면 화내고. 누가 그런 데서 치고 싶겠어?",
		"REMILIA가 왜 문을 닫았는지, 위에 가면 알 수 있겠지.",
		"아, 사돌이가 널 찾더라. 마을에 가 봐.",
	])
	open_boss_gate()
	unmark("wrecker")
