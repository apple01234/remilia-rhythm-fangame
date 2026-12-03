extends MapScript
## 마술사의 방: Diamond 승급전 b10 룰렛 마술사 (랜덤 옵션 강제)


func layout() -> Array:
	return [
		"##############",
		"#cc*cccccc*cc#",
		"#cccccc1ccccc#",
		"#c*cccccccc*c#",
		"#ccc2cccccccc#",
		"#cccccccccccc#",
		"#cccccc{ccccc#",
		"#######<######",
	]


func base_tile() -> String:
	return "c"


func title() -> String:
	return "마술사의 방"


func bgm() -> String:
	return "cave"


func setup() -> void:
	exit_to(at("<"), Vector2i.DOWN, "cave_3", "}")
	person("magician", at("1"), talk_magician, Vector2i.DOWN, not GameState.won("b10"))
	chest(at("2"), "cave_boss_chest", {"points": 150})


func talk_magician() -> void:
	if GameState.won("b10"):
		await say("magician", ["마스터의 탑은 래더 게이트로. 탑 출입증은 잃어버리지 말고."])
		return
	await say("magician", [
		"룰렛 섬을 건너왔군! 운이 좋았나, 실력이 좋았나?",
		"내 무대에선 룰렛이 전부야. 이번 판은 [랜덤] 옵션이 강제로 걸린다!",
		"레인이 뒤섞여도 박자는 그대로야. 귀를 믿어 봐.",
	])
	if await ask("magician", "승급전을 시작할까?", ["시작!", "준비하고 올게요"]) != 0:
		return
	if not await battle("b10"):
		return
	set_tier(6)
	await say("magician", [
		"이런, 내 룰렛이 졌어!",
		"재밌었지? 룰렛 방송이 재밌는 건 결과보다 같이 웃는 시간 때문이래.",
		"이건 마스터의 탑 출입증이야. 탑 관리자가 레엄령의 비밀을 알고 있을 거야.",
	])
	give_item("tower_pass")
	unmark("magician")
