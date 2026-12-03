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
	exit_to(at("<"), Vector2i.DOWN, "highway_2", "}")
	person("wrecker", at("1"), talk_wrecker, Vector2i.DOWN, not GameState.won("b04"))
	chest(at("2"), "hw3_chest", {"points": 90})
	sign_post(at(";"), ["렉카 차고", "\"사고 난 도전자 견인합니다. 24시간 영업\""])


func talk_wrecker() -> void:
	if GameState.won("b04"):
		await say("wrecker", ["사자가 너를 찾던데? 마을에 한번 가 봐.", "...그리고 그 블랙박스, 잘 간직해."])
		return
	if not has_item("blackbox"):
		await say("wrecker", ["또 사고 난 도전자냐? 견인해 줄까?", "...아니라고? 그럼 블랙박스부터 챙겨 와. 여기 사고는 전부 블랙박스로 판정하거든."])
		return
	await say("wrecker", [
		"블랙박스를 모았군. 영상 봤어?",
		"나도 수백 번 봤지. REMILIA한테 치인 도전자들 영상.",
		"이상하게도 다들 지고 나서... 다시 래더에 오더라고.",
		"Bronze 승급전이다. 렉카는 브레이크가 없어!",
	])
	if await ask("wrecker", "승급전을 시작할까?", ["시작!", "준비하고 올게요"]) != 0:
		return
	if not await battle("b04"):
		return
	set_tier(2)
	await say("wrecker", [
		"크윽, 견인당한 건 나였군.",
		"소문 하나 알려 주지. 레엄령이 선포되기 직전에 래더가 엉망이었대.",
		"이기려고 상대를 깎아내리고, 지면 화내고... 아무도 즐겁지 않은 래더.",
		"REMILIA가 왜 문을 닫았는지, 위에 가면 알 수 있겠지.",
		"아, 사자가 너를 찾더라. 마을에 가 봐.",
	])
	unmark("wrecker")
