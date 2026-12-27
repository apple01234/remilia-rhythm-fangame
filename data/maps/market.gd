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
		"T.GGGGGGGGGGGGGGGGGGGGGG.T",
		"T.GKKKGGGGG;GGGGGGGKKKGG.T",
		"T.GG3GGGGGGGGGGGGGGG4GGG.T",
		"T.GGGGGGGGGGGGGGGGGGGGGG.T",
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
	sign_post(at(";"), ["황금 시장", "\"바꾸고, 또 바꾸고, 결국 금이 된다\"", "북쪽 건물: 상인 조합 (초대장 필요 · 코드잭과 '황금 호가' 정밀 감정 주의)", "동쪽 길: 시장 창고"])
	chest(at("!"), "market_chest", {"points": 100})
	person("merchant", Vector2i(19, 10), func():
		await say("merchant", ["황금 시장 한정 스킨 부티크야! 시장에서만 파는 옷이랑 노트 보고 가."])
		await open_skin_shop("market")
	, Vector2i.DOWN)


## 교환 상인: need가 있으면 give로 바꿔 준다 (need가 ""면 그냥 준다)
func trader(look: String, cell: Vector2i, need: String, give: String, lines: Array) -> void:
	var a := person(look, cell, func(): pass, Vector2i.DOWN)
	a.data["need"] = need
	a.data["give"] = give
	a.data["mark"] = _trade_ready(need, give)
	a.on_interact = func():
		a.facing = -field.player.facing
		if flag("traded_" + give):
			if GameState.won("b12"):
				await say(look, ["스칼렛 성 정복자 {player}! 래더가 다시 열려서 시장 매출이 두 배로 뛰었어!"])
			elif GameState.won("b07"):
				await say(look, ["조합장님까지 꺾은 단골 {player} 아니야? 다음엔 서비스 팍팍 챙겨 줄게!"])
			else:
				await say(look, ["좋은 거래였어!"])
		elif need == "" or has_item(need):
			await say(look, lines)
			if need != "":
				take_item(need)
			set_flag("traded_" + give)
			give_item(give)
			await narrate(["아이템 획득!  %s" % Items.name_of(give), Items.desc_of(give)])
			for b in field.actors.get_children():
				if b is Actor and b.data.has("give"):
					b.data["mark"] = _trade_ready(b.data["need"], b.data["give"])
					b.queue_redraw()
		else:
			await say(look, ["우리 가게도 구경하고 가. 지금은 바꿀 만한 게 없네."])


func _trade_ready(need: String, give: String) -> bool:
	return not flag("traded_" + give) and (need == "" or has_item(need))
