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
			"{player}, 오랜만이구먼. 레밀리아는 잘 지내던가?",
			"래더가 열리고 나선 영 낚싯대를 빌리러 안 와. 저 자리 비워 놨는데.",
		]
		if GameState.fish_log.has("scarlet_fish"):
			lines.append("그런데 스칼렛 피시는 어떻게 낚았나? 그건 나도 몇 번 놓쳤는데 말이야.")
		await say("fisher", lines)
		return
	if GameState.won("b06"):
		var lines := ["황금 시장은 래더 게이트로 가게. 거긴 흥정 한번 시작하면 날이 새는 동네야."]
		if GameState.fish_log.has("scarlet_fish"):
			lines.append("잠깐, 스칼렛 피시까지 낚았다고? 허, 이거 낚싯대도 자네한테 물려줘야겠군.")
		await say("fisher", lines)
		return
	if not has_item("silver_scale"):
		await say("fisher", ["쉿, 찌 좀 보고.", "나랑 한 판 하려면 서쪽 은빛 호수 섬에서 전설의 은빛 비늘부터 구해 오게."])
		return
	await say("fisher", [
		"어디 보세. 비늘에 은빛이 도는군. 제대로 낚았어.",
		"한 손은 줄을 꽉 잡고, 다른 손은 가볍게. 롱노트 누른 채로 옆에 내려오는 걸 치면 되네.",
		"Silver 승급전일세. ‘대어 입질’이 오면 판정이 깐깐해져. 서두르지 말게.",
	])
	if await ask("fisher", "한 번 던져 볼까?", ["시작!", "준비하고 올게요"]) != 0:
		return
	if not await battle("b06"):
		return
	set_tier(3)
	await say("fisher", [
		"됐네. 이제 줄 놔도 돼.",
		"레밀리아도 저기 자주 앉았지. 한번 앉으면 세 시간씩.",
		"낚시는 십 분이면 끝나. 방송 끈다고 인사하는 데 두 시간 오십 분이 걸려.",
		"황금 시장으로 가는 래더 게이트는 내가 열어 두겠네.",
	])
	open_boss_gate("래더 게이트에 황금 시장이 열렸다!")
	unmark("fisher")
