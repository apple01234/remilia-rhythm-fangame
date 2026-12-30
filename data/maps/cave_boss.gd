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
			"{player}, 레밀리아한테도 그 솜씨를 보여 줬다며? 이번엔 그쪽이 놀랐겠군!",
			"다음 공연 땐 자네를 객석에 앉혀야겠어. 무대에 올렸다간 내가 박수만 치다 끝날 테니.",
		])
		return
	if GameState.won("b10"):
		await say("magician", ["{player}, 아직 여기 있나? 출입증은 챙겼지?", "래더 게이트로 가면 마스터의 탑이 나올 걸세."])
		return
	await say("magician", [
		"들어올 때 룰렛은 잘 돌아가던가?",
		"원래는 무대에서 돌렸지. 한창 치다가 손이 딱 꼬이게 말이야.",
		"그런데 레밀리아가 딱 한 번 보더니, 박자에 맞춰 거꾸로 돌려 버리더군.",
		"그날로 입구에 내놨네. 오늘은 아무 장치도 없이 180 BPM 그대로야.",
		"Ramma 승급전일세. 정확도 90%면 통과지.",
	])
	if await ask("magician", "자, 막을 올려 볼까?", ["시작!", "잠깐 준비하고 올게"]) != 0:
		return
	if not await battle("b10"):
		return
	set_tier(6)
	await say("magician", [
		"입구에 갖다 놓길 잘했군. 자네도 거꾸로 돌릴 뻔했어.",
		"마스터의 탑 출입증일세. 탑 관리자에게 그날 얘기를 청해 보게. 래더가 닫히는 걸 직접 본 사람이야.",
	])
	give_item("tower_pass")
	open_boss_gate("래더 게이트에 마스터의 탑이 열렸다!")
	unmark("magician")
