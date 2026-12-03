extends MapScript
## 은빛 호수 섬: 레버로 다리 철문을 열며 건너고, 낚시 포인트에서 은빛 비늘을 낚는다


func layout() -> Array:
	return [
		"~~~~~~~~~~~~~~~~~~~~~~~~",
		"~.....~~~.....~~~~.....~",
		"~.1...~~~..2..~~~~..$..~",
		"~.....~~~.....~~~~.....~",
		"~.....~~~.....~~~~.....~",
		"~.....B&B.....B!BB....)>",
		"~.....~~~.....~~~~.....~",
		"~..3..~~~..4..~~~~..5..~",
		"<{....~~~.....~~~~..6..~",
		"~~~~~~~~~~~~~~~~~~~~~~~~",
	]


func title() -> String:
	return "은빛 호수 섬"


func bgm() -> String:
	return "lake"


func setup() -> void:
	clue_npc("frog", at("6"), "frogs", "frog_islands", ["개굴! 나는 '미'! 합창은 내가 첫 번째로 연다고!"], ["개굴개굴. 섬 위는 조용해서 연습하기 좋아."])
	exit_to(at("<"), Vector2i.LEFT, "lake_shore", ")")
	exit_to(at(">"), Vector2i.RIGHT, "lake_reeds", "{")
	lever(at("1"), "lake_a")
	lever(at("2"), "lake_b")
	gate(at("&"), "lake_a")
	gate(at("!"), "lake_b")
	sign_post(at("3"), ["다리 철문은 섬마다 있는 레버로 연다."])
	chest(at("4"), "lake_chest_a", {"points": 80})
	chest(at("5"), "lake_chest_b", {"option": "mirror"})
	spawn("sign", at("$"), {"on_interact": fish})


func fish() -> void:
	if has_item("silver_scale") or GameState.won("b06"):
		await narrate(["물결이 잔잔하다. 전설의 물고기는 이미 만났다."])
		return
	if not has_item("fishing_rod"):
		await narrate(["낚시 포인트. 물속에서 은빛이 번쩍인다.", "낚싯대가 있으면 좋을 텐데."])
		return
	await narrate(["낚싯대를 던졌다..."])
	for q: String in ["찌가 살짝 흔들린다...", "찌가 또 살짝 흔들린다...", "찌가 쑥 들어갔다!"]:
		var choice := await ask("system", q, ["당긴다!", "기다린다"])
		if (choice == 0) != q.contains("쑥"):
			await narrate(["놓쳤다... 물고기가 도망갔다. 다시 던져 보자."])
			return
	await narrate(["월척이다! 은빛 비늘이 반짝이는 전설의 물고기를 낚았다.", "비늘 하나를 기념으로 챙기고 물고기는 놓아주었다."])
	give_item("silver_scale")
