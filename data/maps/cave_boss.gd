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
	if GameState.won("b10"):
		place_boss_gate()


func talk_magician() -> void:
	if GameState.won("b10"):
		await say("magician", ["{player}, 넌 진짜 운빨이 아니라 순수 손힘으로 뚫은 거더라.", "마스터의 탑은 래더 게이트로 가면 돼. 출입증 잘 챙기고."])
		return
	await say("magician", [
		"룰렛 섬을 여기까지 건너왔네. 눈썰미 하나는 진짜 인정해 줘야겠다.",
		"이번 판(Ramma)은 기믹도 꼼수도 없어. 정면 승부로 끝까지 버텨 봐!",
		"목표 정확도 90% 넘기면 통과야. 손가락 풀고 들어와!",
	])
	if await ask("magician", "Ramma 승급전, 바로 시작할까?", ["시작!", "잠깐 준비하고 올게"]) != 0:
		return
	if not await battle("b10"):
		return
	set_tier(6)
	await say("magician", [
		"와... 속임수 없이 붙여도 내가 밀리네. 진짜 대단하다.",
		"이건 마스터의 탑 출입증이야. 래더가 왜 막혔는지는 탑 관리자한테 직접 들어 봐.",
	])
	give_item("tower_pass")
	open_boss_gate("래더 게이트에 마스터의 탑이 열렸다!")
	unmark("magician")
