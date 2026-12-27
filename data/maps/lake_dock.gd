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
			"래더가 다시 열렸다는 소리에 낚싯대 대신 키보드 잡는 손님들이 늘었어. 그 아가씨도 이제 웃고 있겠지.",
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
		"허, 잔물결 하나 안 이는구나. 손끝에 힘이 있네.",
		"...품에 그 낡은 블랙박스, 어디서 많이 본 물건이군.",
		"예전에 REMILIA가 여기서 낚시를 한 적이 있어. 그땐 웃으면서 그러더군. 지는 건 괜찮은데, 아무도 즐기지 않는 판이 제일 싫다고.",
		"황금 시장으로 가는 래더 게이트를 열어 두마.",
	])
	open_boss_gate("래더 게이트에 황금 시장이 열렸다!")
	unmark("fisher")
