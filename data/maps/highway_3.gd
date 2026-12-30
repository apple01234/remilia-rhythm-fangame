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
			"{player}, 그 블랙박스 끝내 성까지 들고 갔구먼.",
			"요새는 차고에 와서들 영상을 틀어 달래. 누가 이겼나 말고, 어디서 어떻게 쳤나 보겠다고.",
		])
		return
	if GameState.won("b04"):
		await say("wrecker", ["사돌이가 널 찾더라. 광장에 가 봐.", "그리고 그 블랙박스, 잃어버리지 마라."])
		return
	if not has_item("blackbox"):
		await say("wrecker", ["또 사고 났어? 어디까지 끌어다 줄까?", "아, 승급전? 그럼 고속도로에서 블랙박스 세 조각부터 찾아 와. 여긴 영상 없인 판정 안 해."])
		return
	await say("wrecker", [
		"그걸 다 주워서 맞췄네. 영상은 봤나?",
		"보통은 들이받힌 쪽 영상만 남아.",
		"근데 이건 레밀리아 목소리까지 들어 있더라. 끝에 뭐라던가?",
		"Bronze 승급전이다. 양손 번갈아 치는 데님, 거기에 ‘터보 오버드라이브’까지. 밀리면 바로 견인이다.",
	])
	if await ask("wrecker", "시동 걸까?", ["시작!", "준비하고 올게요"]) != 0:
		return
	if not await battle("b04"):
		return
	set_tier(2)
	await say("wrecker", [
		"브레이크 한 번을 안 밟네. 통과.",
		"예전엔 여기서 블랙박스 틀면 다들 자기 얘기라며 웃었거든.",
		"나중엔 누가 못 쳤나 따지려고 돌려 보더라. 그때부터 난 안 틀어.",
		"아, 사돌이가 널 찾더라. 마을 광장에 가 봐.",
	])
	open_boss_gate()
	unmark("wrecker")
