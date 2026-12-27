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
		"동굴 입구 룰렛, 잘 돌아가던가?",
		"원래 저걸 무대 위에서 돌렸어. 치는 사람 손이 꼬이게.",
		"레밀리아가 딱 한 번 보더니 박자 맞춰서 룰렛을 반대로 돌리더라.",
		"그 뒤로 입구에 갖다 놨어. 여기선 180 BPM 그대로 간다.",
		"Ramma 승급전이야. 정확도 90%면 통과.",
	])
	if await ask("magician", "Ramma 승급전, 바로 시작할까?", ["시작!", "잠깐 준비하고 올게"]) != 0:
		return
	if not await battle("b10"):
		return
	set_tier(6)
	await say("magician", [
		"…입구에 두길 잘했네. 너도 거꾸로 돌릴 뻔했어.",
		"이건 마스터의 탑 출입증이야. 위층 탑 관리자는 예전 래더가 닫히던 날을 직접 지켜본 사람이니 가서 얘기 들어 봐.",
	])
	give_item("tower_pass")
	open_boss_gate("래더 게이트에 마스터의 탑이 열렸다!")
	unmark("magician")
