extends MapScript
## 선착장: Silver 승급전 b06 낚시꾼


func layout() -> Array:
	return [
		"~~~~~~~~~~~~~~~~",
		"~~~~BBBBBBBB~~~~",
		"~~~~BBBB1BBB~~~~",
		"~~~~BBBBBBBB~~~~",
		"~~~~~~~BB~~~~~~~",
		"sssssssBBssss2ss",
		"<{ssssssssssss;s",
		"ssssssssssssssss",
		"~~~~~~~~~~~~~~~~",
	]


func base_tile() -> String:
	return "s"


func title() -> String:
	return "은빛 선착장"


func bgm() -> String:
	return "lake"


func setup() -> void:
	exit_to(at("<"), Vector2i.LEFT, "lake_reeds", "}")
	person("fisher", at("1"), talk_fisher, Vector2i.DOWN, not GameState.won("b06"))
	chest(at("2"), "dock_chest", {"points": 100})
	sign_post(at(";"), ["\"고기는 기다리는 자에게 온다\""])
	if GameState.won("b06"):
		place_boss_gate()


func talk_fisher() -> void:
	if GameState.won("b12"):
		var lines := [
			"허, {player}. 스칼렛 성의 REMILIA까지 뚫고 돌아왔구먼.",
			"요즘 레밀리아가 낚싯대 빌리러 안 오네. 래더가 다시 열려서 그런가 봐.",
		]
		if GameState.fish_log.has("scarlet_fish"):
			lines.append("거기다 전설의 스칼렛 피시까지 낚았다니... 넌 진짜 낚시도 리듬도 끝판왕이구나.")
		await say("fisher", lines)
		return
	if GameState.won("b06"):
		var lines := ["황금 시장은 래더 게이트로 가면 돼. 거긴 말발이 센 동네야."]
		if GameState.fish_log.has("scarlet_fish"):
			lines.append("...잠깐, 스칼렛 피시까지 낚은 거야? 낚시꾼 체면이 말이 아니네, 하하!")
		await say("fisher", lines)
		return
	if not has_item("silver_scale"):
		await say("fisher", ["...쉿. 물고기 도망간다.", "나랑 겨루고 싶으면 서쪽 '은빛 호수 섬'에서 전설의 은빛 비늘부터 낚아 와."])
		return
	await say("fisher", [
		"그 비늘... 진짜 전설의 물고기를 낚았군.",
		"성급하게 당기면 줄이 끊어져. 한 손으로 길게 잡고 다른 손으로 잔물결을 치는 롱노트 기술도 마찬가지야.",
		"Silver 승급전이다. '대어 입질'이 오면 정밀한 박자로 끝까지 놓지 말고 따라와.",
	])
	if await ask("fisher", "승급전을 시작할까?", ["시작!", "준비하고 올게요"]) != 0:
		return
	if not await battle("b06"):
		return
	set_tier(3)
	await say("fisher", [
		"됐어. 이제 줄 놓아도 돼.",
		"레밀리아도 저 자리에 자주 앉았어. 한 번 앉으면 세 시간씩.",
		"낚시는 십 분이면 끝나. 이제 방송 끈다고 인사하는 데 두 시간 오십 분이 걸려.",
		"황금 시장으로 가는 래더 게이트를 열어 두마.",
	])
	open_boss_gate("래더 게이트에 황금 시장이 열렸다!")
	unmark("fisher")
