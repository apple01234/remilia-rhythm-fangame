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
	person("merchant", at("3"), talk_merchant)
	if GameState.won("b07"):
		place_boss_gate()


func talk_merchant() -> void:
	if GameState.won("b12"):
		await say("merchant", ["{player} 님, 오늘도 조합장님 찾으세요? 장부 뒤에 모니터 숨겨 놓고 래더 중계 보시던데요."])
	elif GameState.won("b07"):
		await say("merchant", ["요새 조합장님이 금고 열 때마다 그러세요. ‘그 친구한테 보너스를 너무 후하게 쳐 줬나?’"])
	elif has_item("trade_5"):
		await say("merchant", [
			"그거 골드 레코드 맞죠? 조합장님, 손님 오셨어요!",
			"같은 키를 연달아 치는 코드잭 조심하세요. ‘황금 호가’ 때는 판정이 까다로운 대신 PERFECT마다 1 P씩 더 쳐 주세요.",
		])
	else:
		await say("merchant", ["조합장님이 골드 레코드라면 사족을 못 쓰세요.", "시장에 가서 물건을 하나씩 바꿔 보세요. 골드 레코드만 가져오면 금방 만나실 수 있어요."])


func talk_guild() -> void:
	if GameState.won("b12"):
		await say("guild", [
			"{player}, 내 생애 제일 잘한 거래가 뭔지 아나? 자네한테 그 참가권을 내준 걸세.",
			"래더가 열리니 손님이 돌아오더군. 덕분에 장부를 한 권 더 사야겠어.",
		])
		return
	if GameState.won("b07"):
		await say("guild", ["결승 참가권은 챙겼나? 사돌 마을 트기장에 가서 보여 주게."])
		return
	if not has_item("trade_5"):
		await say("guild", ["지금은 장부 마감하느라 바쁘네.", "뭐, 골드 레코드를 가져왔다면 얘기가 달라지지만."])
		return
	await say("guild", [
		"어디 보세. 골드 레코드 한 장… 밑천이 사과 하나였다고?",
		"레밀리아는 꼭 풋사과로 시작하더군. 빨간 건 거들떠도 안 봐.",
		"같은 자리를 여러 손가락으로 연달아 칠 걸세. ‘황금 호가’가 뜨면 PERFECT 하나에 1 P씩, 딱 30 P까지만 쳐 주지.",
		"자, Gold 승급전일세. 거래 조건은 이만하면 괜찮나?",
	])
	if await ask("guild", "그럼 시작해 볼까?", ["시작!", "준비하고 올게요"]) != 0:
		return
	if not await battle("b07"):
		return
	take_item("trade_5")
	set_tier(4)
	await say("guild", [
		"어디, 장부 좀 보세. 레코드 한 장 받았고, 이제 참가권을 내줄 차례군.",
		"트기장에 가면 레밀리아가 중계하던 자리 옆에 카메라가 있네. 거기 보고 인사하게.",
		"자, 레코드 한 장에 참가권 한 장. 사돌 마을 트기장 결승에서 쓰게.",
	])
	give_item("arena_ticket")
	await say("guild", [
		"래더가 막히고 장사도 영 시원찮았는데, 일요일엔 좀 북적이겠어.",
		"챔피언을 이기면 백금 설원으로 가는 길도 열릴 걸세.",
	])
	open_boss_gate()
	unmark("guild")
