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


func on_enter() -> void:
	set_flag("reached_cave_boss")


func talk_magician() -> void:
	if GameState.won("b12"):
		await say("magician", [
			"하하! 내가 괜히 속임수를 접은 게 아니지? 그 REMILIA를 정면으로 꺾어 버리다니, {player}!",
			"이제 나도 관객 앞에서 당당히 순수 Ramma 쇼를 열 수 있겠어. 언제든 다시 무대 서자고!",
		])
		return
	if GameState.won("b10"):
		await say("magician", ["{player}, 넌 진짜 운빨이 아니라 순수 손힘으로 뚫은 거더라.", "마스터의 탑은 래더 게이트로 가면 돼. 출입증 잘 챙기고."])
		return
	await say("magician", [
		"룰렛 섬이랑 수정 미궁을 여기까지 뚫고 왔네. 눈썰미 하나는 진짜 인정해 줘야겠다.",
		"이름은 룰렛 마술사지만... 의아하지? 왜 내 본 무대엔 기믹도 꼼수도 없냐고.",
		"옛날엔 나도 무대에 온갖 속임수 기믹을 깔아 두고 으스댔거든. 근데 어느 날 찾아온 REMILIA가 내 조작된 무대를 순수 4키 실력으로 산산조각 내 버리더라.",
		"그날 웃으면서 트릭 카드를 전부 접어 버렸지. 룰렛은 동굴 입구 워밍업으로만 남기고, 여기서부턴 순수 180 BPM Ramma 점프스트림·핸드스트림 정면 승부야!",
		"목표 정확도 90% 넘기면 통과다. 속임수 없는 진짜 마술, 손가락 풀고 받아 봐!",
	])
	if await ask("magician", "Ramma 승급전, 바로 시작할까?", ["시작!", "잠깐 준비하고 올게"]) != 0:
		return
	if not await battle("b10"):
		return
	set_tier(6)
	await say("magician", [
		"와... 속임수 없이 붙여도 내가 밀리네. 그날 REMILIA랑 붙었을 때랑 똑같은 전율이 왔어.",
		"이건 마스터의 탑 출입증이야. 위층 탑 관리자는 예전 래더가 닫히던 날을 직접 지켜본 사람이니 가서 얘기 들어 봐.",
	])
	give_item("tower_pass")
	open_boss_gate("래더 게이트에 마스터의 탑이 열렸다!")
	unmark("magician")
