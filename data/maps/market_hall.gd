extends MapScript
## 상인 조합: Gold 승급전 b07 상인 조합장


func layout() -> Array:
	return [
		"wwwwwwwwwwwwww",
		"wFFFFFFFFFFFFw",
		"wFFFFFF1FFFFFw",
		"wFFFFFFFFFFFFw",
		"wF2FFFFFFFF3Fw",
		"wFFFFFFFFFFFFw",
		"wFFFFFF@FFFFFw",
		"wwwwwwwDwwwwww",
	]


func base_tile() -> String:
	return "F"


func title() -> String:
	return "상인 조합"


func bgm() -> String:
	return "market"


func setup() -> void:
	door(Vector2i(7, 7), "market", "{", Vector2i.DOWN)
	person("guild", at("1"), talk_guild, Vector2i.DOWN, not GameState.won("b07"))
	chest(at("2"), "hall_chest", {"option": "fade"})
	talker("merchant", at("3"), ["조합장님은 골드 레코드를 모으셔.", "그거 없이 가면 말도 안 붙여 주실걸?"])
	if GameState.won("b07"):
		place_boss_gate()


func talk_guild() -> void:
	if GameState.won("b07"):
		await say("guild", ["트기장 결승 참가권은 챙겼지? 사돌 마을 트기장으로 가 봐."])
		return
	if not has_item("trade_5"):
		await say("guild", ["바쁘다, 바빠. 장사꾼은 시간이 돈이야.", "...골드 레코드라도 들고 오면 모를까."])
		return
	await say("guild", [
		"그건... 골드 레코드! 사과 하나에서 여기까지 왔다고?",
		"하하! 장사꾼의 피가 흐르는구먼.",
		"시장 바닥에선 계산 빠른 쪽이 이기지. Gold 승급전으로 장부 좀 맞춰 볼까?",
	])
	if await ask("guild", "승급전을 시작할까?", ["시작!", "준비하고 올게요"]) != 0:
		return
	if not await battle("b07"):
		return
	take_item("trade_5")
	set_tier(4)
	await say("guild", [
		"거래 성사! 이 실력이면 어딜 가도 본전은 뽑겠군.",
		"대신 이걸 주마. 사돌 마을 트기장 결승 참가권이야.",
	])
	give_item("arena_ticket")
	await say("guild", [
		"래더가 막히고 장사도 영 시원찮았는데, 이제 좀 북적이겠어.",
		"트기장 챔피언을 이기면 백금 설원 길이 열릴 거다.",
	])
	open_boss_gate()
	unmark("guild")
