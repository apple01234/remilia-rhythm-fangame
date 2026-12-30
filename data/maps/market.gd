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
			await say("guild", ["(문 너머에서) 초대장부터 보여 주게. 없으면 동쪽 창고 금고에 가 보고."])
			field.player.reset_to(Vector2i(12, 4), Vector2i.DOWN)
			return
		await go("market_hall", "@", Vector2i.UP)
	)
	exit_to(at(">"), Vector2i.RIGHT, "market_warehouse", "{")
	place_gate()
	trader("merchant", at("1"), "", "trade_1", ["자, 맛보고 가세요. 첫 사과는 그냥 드립니다!", "먹기 아까우시면 다른 가게에 가서 바꿔 보셔도 좋고요."])
	trader("villager", at("2"), "trade_1", "trade_2", ["그 사과 싱싱하네! 내 사과 주스랑 바꿀래?"])
	trader("kid", at("3"), "trade_2", "trade_3", ["와, 사과 주스! 나 지금 당장 마시고 싶은데, 이 쿠폰 다 줄 테니까 바꿔 주라!"])
	trader("metronome", at("4"), "trade_3", "trade_4", ["주스 쿠폰이 한 묶음이나? 마침 목이 탔는데.", "내 헤드폰이랑 바꾸세. 겉은 좀 낡아도 박자는 또렷하게 들린다네."])
	trader("dealer", at("5"), "trade_4", "trade_5", ["잠깐, 그 헤드폰 좀 보자. 이거 구하려고 내가 몇 군데를 돌았는데!", "내 골드 레코드랑 바꾸자. 조합장이 눈독 들이던 거야."])
	sign_post(at(";"), ["황금 시장", "\"바꾸고, 또 바꾸고, 결국 금이 된다\"", "북쪽 건물: 상인 조합 (초대장 필요 · 코드잭과 '황금 호가' 정밀 감정 주의)", "동쪽 길: 시장 창고"])
	chest(at("!"), "market_chest", {"points": 100})
	person("merchant", Vector2i(19, 10), func():
		await say("merchant", ["황금 시장에서만 파는 옷이랑 노트예요. 한번 보고 가세요!"])
		await open_skin_shop("market")
	, Vector2i.DOWN)


# 거래 전, 거래 직후, 조합장전 이후, 엔딩 이후
const TRADE_TALK := {
	"merchant": [
		"사과 하나 맛보고 가세요.",
		"사과는 벌써 바꾸셨어요? 어디까지 바꾸시나 저도 좀 봅시다.",
		"사과 하나가 결승 참가권이 됐다면서요? 내일부턴 값을 좀 올려야겠는데요.",
		"{player} 님, 이번엔 하나 드세요. 바꾸지 마시고요.",
	],
	"villager": [
		"사과 한 알만 있으면 주스를 짤 텐데. 저쪽 과일 가게에 가 봤어?",
		"그 사과 참 달더라. 주스로 짜기 아깝던데?",
		"트기장 갈 때 목마르면 들러. 내가 주스 한 병 챙겨 줄게.",
		"래더 열리고 밤새 치는 손님이 늘었어. 다들 주스부터 찾더라.",
	],
	"kid": [
		"나 쿠폰은 많은데 지금은 사과 주스가 마시고 싶어.",
		"벌써 다 마셨어. 봐, 거품밖에 안 남았지?",
		"내 쿠폰도 결승 참가권이 되는 데 한몫한 거지? 그치?",
		"{player}, 나 주스 마시다 네 경기 봤어. 마지막에 컵 엎을 뻔했잖아!",
	],
	"metronome": [
		"주스 쿠폰 몇 장 있나? 헤드폰 하나 내줄 수 있는데.",
		"헤드폰 왼쪽에서 딸깍 소리가 날 걸세. 그건 내가 달아 놓은 박자기야.",
		"조합장이 장부를 두드리는 소리가 영 엇박이더군. 자네한테 졌다지?",
		"이젠 주스 마실 틈도 없네. 다들 래더에 가기 전에 박자부터 재 달라니.",
	],
	"dealer": [
		"낡은 헤드폰 하나 구해 줘. 메트로놈 장인이 쓰는 거 있잖아.",
		"골드 레코드는 조합장한테 가져가. 그 양반이 제값 쳐 줄 거야.",
		"골드 레코드로 참가권을 받았어? 잠깐, 내가 밑진 건가?",
		"{player}, 이 헤드폰 알아보겠어? 그날 네 경기, 이걸로 들었잖아.",
	],
}


## 교환 상인: need가 있으면 give로 바꿔 준다 (need가 ""면 그냥 준다)
func trader(look: String, cell: Vector2i, need: String, give: String, lines: Array) -> void:
	var a := person(look, cell, func(): pass, Vector2i.DOWN)
	a.data["need"] = need
	a.data["give"] = give
	a.data["mark"] = _trade_ready(need, give)
	a.on_interact = func():
		a.facing = -field.player.facing
		if flag("traded_" + give):
			var stage := 3 if GameState.won("b12") else (2 if GameState.won("b07") else 1)
			await say(look, [TRADE_TALK[look][stage]])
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
			await say(look, [TRADE_TALK[look][0]])


func _trade_ready(need: String, give: String) -> bool:
	return not flag("traded_" + give) and (need == "" or has_item(need))
