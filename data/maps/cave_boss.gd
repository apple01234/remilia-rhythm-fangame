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
		"룰렛 섬을 건너오다니! 운이 좋았을까, 실력이 좋았을까?",
		"외워 온 배치는 소용없어. 이번 판은 무조건 랜덤이거든!",
		"레인이 뒤섞여도 박자는 그대로야. 귀를 믿어 봐.",
	])
	if await ask("magician", "승급전을 시작할까?", ["시작!", "준비하고 올게요"]) != 0:
		return
	if not await battle("b10"):
		return
	set_tier(6)
	await say("magician", [
		"랜덤을 눈으로 다 읽네. 속임수가 안 통하는걸.",
		"그 표정 좀 봐. 나도 덩달아 웃음이 나잖아.",
		"이건 마스터의 탑 출입증이야. 래더가 왜 막혔는지는 탑 관리자에게 물어봐.",
	])
	give_item("tower_pass")
	unmark("magician")
