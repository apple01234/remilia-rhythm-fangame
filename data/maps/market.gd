extends MapScript
## 황금 시장 (Gold 지역 1): 사과에서 골드 레코드까지 물물교환


func layout() -> Array:
	return [
		"TTTTTTTTTTTTTTTTTTTTTTTTTT",
		"T.RRRRRRRRRRRRRRRRRRRRRR.T",
		"T.RRRRRRRRRRRRRRRRRRRRRR.T",
		"T.WWWWWWWWWWDWWWWWWWWWWW.T",
		"T.GGGGGGGGGG{GGGGGGGGGGG.T",
		"T.GKKKGGGGGGGGGGGGGKKKGG.T",
		"T.GG1GGGGGGGGGGGGGGG2GGG.T",
		"T.GGGGGGGGGGGGGGGGGG6GGG.T",
		"T.GKKKGGGGG;GGGGGGGKKKGG.T",
		"T.GG3GGGGGGGGGGGGGGG4GGG.T",
		"T.GGGGGG7GGG8GGG9GGG0GGG.T",
		"T.GKKKGGGGGGGGGGGGGGGGGG.T",
		"T.GG5GGGGGGGGGGGGGGG!GGG.T",
		"T.....%.......,.........)>",
		"T.....+..................T",
		"TTTTTTTTTTTTTTTTTTTTTTTTTT",
	]


func base_tile() -> String:
	return "G"


func title() -> String:
	return "황금 시장 (Gold)"


func bgm() -> String:
	return "market"


func setup() -> void:
	person("appraiser", at("6"), talk_appraiser, Vector2i.DOWN, not Errands.done("record"))
	sign_post(at("7"), ["레코드: 'Sunday Arena'", "45회전. 라벨 구석에 찍은 해가 적혀 있다.", "홈은 바깥에서 안쪽으로 돈다."])
	sign_post(at("8"), ["레코드: 'Cold Brew'", "33회전. 홈은 바깥에서 안쪽으로 돈다.", "라벨 아래쪽에 찍은 해가 작게 적혀 있다."])
	sign_post(at("9"), ["레코드: 'Crimson Rank'", "33회전. 라벨에 찍은 해가 또렷하다.", "...그런데 홈이 안쪽에서 바깥으로 돈다."])
	sign_post(at("0"), ["레코드: 'First Match'", "라벨에 찍은 해가 적혀 있고, 홈은 바깥에서 안쪽으로 돈다.", "45회전."])
	trigger(Vector2i(12, 3), func():
		if not has_item("guild_invite"):
			await say("guild", ["(문 너머에서) 초대장 없는 사람은 못 들어와! 초대장은 동쪽 창고 금고에 있다네."])
			field.player.reset_to(Vector2i(12, 4), Vector2i.DOWN)
			return
		await go("market_hall", "@", Vector2i.UP)
	)
	exit_to(at(">"), Vector2i.RIGHT, "market_warehouse", "{")
	place_gate()
	trader("merchant", at("1"), "", "trade_1", ["어서 와! 처음 왔구나. 사과 하나 먹어 봐, 공짜야!", "시장에선 물건을 바꾸고 또 바꾸는 게 재미지."])
	trader("villager", at("2"), "trade_1", "trade_2", ["그 사과 싱싱하네! 내 사과 주스랑 바꿀래?"])
	trader("kid", at("3"), "trade_2", "trade_3", ["사과 주스다! 내 주스 쿠폰 묶음 줄게, 바꾸자!"])
	trader("metronome", at("4"), "trade_3", "trade_4", ["쿠폰 묶음이라... 마침 목이 말랐는데.", "이 낡은 헤드폰이랑 바꾸지. 음질은 의외로 좋다네."])
	trader("dealer", at("5"), "trade_4", "trade_5", ["오, 그 헤드폰! 리듬게이머들 사이에서 전설인 모델인데?", "골드 레코드랑 바꿔 주지. 조합장이 탐내던 물건이야."])
	sign_post(at(";"), ["황금 시장", "\"바꾸고, 또 바꾸고, 결국 금이 된다\"", "북쪽 건물: 상인 조합 (초대장 필요)", "동쪽 길: 시장 창고"])
	chest(at("!"), "market_chest", {"points": 100})


## 교환 상인: need가 있으면 give로 바꿔 준다 (need가 ""면 그냥 준다)
func trader(look: String, cell: Vector2i, need: String, give: String, lines: Array) -> void:
	var a := person(look, cell, func(): pass, Vector2i.DOWN)
	a.data["need"] = need
	a.data["give"] = give
	a.data["mark"] = _trade_ready(need, give)
	a.on_interact = func():
		a.facing = -field.player.facing
		if flag("traded_" + give):
			await say(look, ["좋은 거래였어!"])
		elif need == "" or has_item(need):
			await say(look, lines)
			if need != "":
				take_item(need)
			set_flag("traded_" + give)
			give_item(give)
			await narrate(["%s을(를) 얻었다." % Items.name_of(give), Items.desc_of(give)])
			for b in field.actors.get_children():
				if b is Actor and b.data.has("give"):
					b.data["mark"] = _trade_ready(b.data["need"], b.data["give"])
					b.queue_redraw()
		else:
			await say(look, ["우리 가게도 구경하고 가. 지금은 바꿀 만한 게 없네."])


func _trade_ready(need: String, give: String) -> bool:
	return not flag("traded_" + give) and (need == "" or has_item(need))


## 의뢰: 가짜 레코드 감별 (진열된 레코드 4장 중 규칙에 맞지 않는 것을 고른다)
func talk_appraiser() -> void:
	if Errands.done("record"):
		await say("appraiser", ["가짜는 치웠어. 눈이 좋더군. 다음에도 부탁하지."])
		return
	if not Errands.started("record"):
		await say("appraiser", [
			"레코드 감정사다. 앞에 진열된 골드 레코드 네 장 중 하나가 가짜라는 제보가 들어왔어.",
			"진짜는 세 가지가 꼭 맞아.",
			"하나, 회전 수는 33 아니면 45.",
			"둘, 라벨에 찍은 해가 적혀 있다.",
			"셋, 홈은 바깥에서 안쪽으로 돈다.",
			"한 장씩 살펴보고 가짜를 알려 줘.",
		])
		await start_errand("record")
	var pick: int = await ask("appraiser", "가짜는 어느 레코드지?", ["Sunday Arena", "Cold Brew", "Crimson Rank", "First Match", "다시 볼게요"])
	if pick == 4:
		await say("appraiser", ["규칙은 셋. 회전 수 33이나 45, 라벨에 찍은 해, 바깥에서 안쪽으로 도는 홈."])
		return
	if pick != 2:
		await say("appraiser", ["땡. 그건 세 가지가 다 맞아. 다시 살펴봐."])
		return
	unmark("appraiser")
	await say("appraiser", ["정답. 거꾸로 도는 홈이라니, 바늘이 바깥으로 튕겨 나가겠지.", "사례금이다. 받아 둬."])
	await finish_errand("record", 150)
