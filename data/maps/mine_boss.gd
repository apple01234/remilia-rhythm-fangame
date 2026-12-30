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
			"{player}, 자네가 레밀리아를 이겼다며?",
			"래더 열렸다는 소리 듣자마자 다들 곡괭이 놓고 뛰어나가더군. 오늘 작업은 여기까지다, 신입.",
		])
		return
	if GameState.won("b03"):
		await say("foreman", ["구릿빛 고속도로는 래더 게이트로 가면 된다.", "거긴 사고가 잦아. 건널 땐 양쪽 다 보고 건너라."])
		return
	await say("foreman", [
		"수습생이 말한 신입이 자네냐?",
		"일단 헬멧부터 써라. 여기선 두 개씩 같이 친다. ‘채굴 압력’ 땐 한 대만 맞아도 아플 거다.",
		"Iron 승급전이다. 자, 양손 올려.",
	])
	if await ask("foreman", "시작해도 되겠나?", ["시작!", "준비하고 올게요"]) != 0:
		return
	if not await battle("b03"):
		return
	set_tier(1)
	await say("foreman", [
		"양손이 딱딱 맞는군. 통과다!",
		"저 기둥에 난 자국 보이냐? 레밀리아가 여기서 연타 연습을 했어.",
		"곡괭이 하나로 저렇게 팠다니까.",
		"좋아하는 게 연타라길래 농담인 줄 알았지.",
		"구릿빛 고속도로로 가는 래더 게이트를 열어 두마.",
	])
	open_boss_gate("래더 게이트에 구릿빛 고속도로가 열렸다!")
	unmark("foreman")
