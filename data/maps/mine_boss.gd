extends MapScript
## 반장실: Iron 승급전 b03 광산 반장


func layout() -> Array:
	return [
		"##############",
		"#::::::::::::#",
		"#:r::::1:::r:#",
		"#:r::::::::r:#",
		"#:r::2:::::r:#",
		"#:r::::::::r:#",
		"#:rrrrrrrrrr:#",
		"#::::::::::::#",
		"#::::::{:::::#",
		"#######<######",
	]


func base_tile() -> String:
	return ":"


func title() -> String:
	return "반장실"


func bgm() -> String:
	return "mine"


func setup() -> void:
	exit_to(at("<"), Vector2i.DOWN, "mine_3", "}")
	person("foreman", at("1"), talk_foreman, Vector2i.DOWN, not GameState.won("b03"))
	chest(at("2"), "mine_boss_chest", {"points": 80})
	if GameState.won("b03"):
		place_boss_gate()


func talk_foreman() -> void:
	if GameState.won("b12"):
		await say("foreman", [
			"허, {player}! 스칼렛 성의 REMILIA까지 뚫고 돌아왔다고?",
			"래더가 다시 열렸다는 소식에 광부 녀석들이 곡괭이 내려놓고 4키 연습하고 있어. 잘해 줬다, 신입!",
		])
		return
	if GameState.won("b03"):
		await say("foreman", ["구릿빛 고속도로는 래더 게이트로 가면 된다.", "거긴 교통사고가 잦은 곳이야. 차 조심하고."])
		return
	await say("foreman", [
		"수습생을 이기고 여기까지 왔다고?",
		"헬멧부터 써라. 여긴 묵직한 동시치기(점프스트림)와 '채굴 압력'을 견뎌야 통과하는 곳이다.",
		"Iron 승급전이다. 녹슬었다고 무시하지 마라!",
	])
	if await ask("foreman", "승급전을 시작할까?", ["시작!", "준비하고 올게요"]) != 0:
		return
	if not await battle("b03"):
		return
	set_tier(1)
	await say("foreman", [
		"박자 감각 괜찮네. 통과다!",
		"옛날 생각나는군. REMILIA도 처음엔 여기서 시작했지.",
		"그땐 \"저격 환영!\"이라며 래더를 웃으면서 돌던 애였는데...",
		"어쩌다 그 녀석이 직접 길까지 막게 됐을까.",
		"구릿빛 고속도로로 가는 래더 게이트를 열어 두마.",
	])
	open_boss_gate("래더 게이트에 구릿빛 고속도로가 열렸다!")
	unmark("foreman")
