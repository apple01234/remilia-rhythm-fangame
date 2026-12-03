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
		"ssssssssss3sssss",
		"~~~~~~~~~~~~~~~~",
	]


func base_tile() -> String:
	return "s"


func title() -> String:
	return "은빛 선착장"


func bgm() -> String:
	return "lake"


func setup() -> void:
	clue_npc("frog", at("3"), "frogs", "frog_dock", ["개굴! 나는 '도'. 두 번째 순서야!"], ["개굴! 배 들어오는 소리 들려?"])
	exit_to(at("<"), Vector2i.LEFT, "lake_reeds", "}")
	person("fisher", at("1"), talk_fisher, Vector2i.DOWN, not GameState.won("b06"))
	chest(at("2"), "dock_chest", {"points": 100})
	sign_post(at(";"), ["\"고기는 기다리는 자에게 온다\""])


func talk_fisher() -> void:
	if GameState.won("b06"):
		await say("fisher", ["황금 시장은 래더 게이트로 가면 돼. 거긴 말발이 센 동네야."])
		return
	if not has_item("silver_scale"):
		await say("fisher", ["...쉿. 물고기 도망간다.", "나랑 겨루고 싶으면 전설의 은빛 비늘부터 보여 줘."])
		return
	await say("fisher", [
		"그 비늘... 진짜 전설의 물고기를 낚았군.",
		"서두르지 않고 기다릴 줄 아는 녀석이구나. 좋아.",
		"Silver 승급전이다. 잔잔한 호수 밑엔 급류가 흐르지!",
	])
	if await ask("fisher", "승급전을 시작할까?", ["시작!", "준비하고 올게요"]) != 0:
		return
	if not await battle("b06"):
		return
	set_tier(3)
	await say("fisher", [
		"허, 내가 낚였군.",
		"하나 알려 주지. 예전에 REMILIA가 여기서 낚시를 한 적이 있어.",
		"그때 그러더군. 지는 건 괜찮은데, 재미없는 판이 제일 싫다고.",
		"황금 시장으로 가는 래더 게이트를 열어 두마.",
	])
	unmark("fisher")
