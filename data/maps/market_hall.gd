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
		await say("merchant", ["스칼렛 성 정복자 {player}님! 조합장님도 요즘 장부 덮어 두고 래더 중계 보시느라 바쁘세요."])
	elif GameState.won("b07"):
		await say("merchant", ["조합장님의 '황금 호가' 정밀 감정을 정면으로 뚫으셨다면서요! 일요일 트기장에서도 멋지게 우승하세요!"])
	elif has_item("trade_5"):
		await say("merchant", [
			"우와, 진짜 골드 레코드를 구해 오셨네요!",
			"조합장님은 몰아치는 코드잭이랑 칼 같은 '황금 호가' 판정이 특기세요. PERFECT마다 보너스 포인트도 얹어 주시니 노려 보세요!",
		])
	else:
		await say("merchant", ["조합장님은 골드 레코드를 모으셔.", "시장에서 물물교환해서 가져오지 않으면 말도 안 붙여 주실걸?"])


func talk_guild() -> void:
	if GameState.won("b12"):
		await say("guild", [
			"허허, {player}! 스칼렛 성을 열고 래더에 다시 호황을 불러오다니, 이거야말로 내 평생 최고의 투자였구먼!",
			"옛날 전성기보다 시장이 더 활기차. 황금 장부 첫 페이지에 네 이름을 굵게 적어 두었네!",
		])
		return
	if GameState.won("b07"):
		await say("guild", ["트기장 결승 참가권은 챙겼지? 사돌 마을 트기장으로 가 봐."])
		return
	if not has_item("trade_5"):
		await say("guild", ["바쁘다, 바빠. 장사꾼은 시간이 돈이야.", "...골드 레코드라도 들고 오면 모를까."])
		return
	await say("guild", [
		"그건... 골드 레코드! 사과 하나에서 여기까지 왔다고?",
		"하하! 예전 래더 전성기 때 REMILIA가 시장 앞을 지나가며 흥을 돋우던 시절이 떠오르는구먼.",
		"내 황금 장부는 대충 어림잡는 법이 없어. 경매 망치 같은 코드잭과 '황금 호가' 정밀 감정 — PERFECT 하나하나를 1 P씩 쳐 주지.",
		"Gold 승급전이다. 네 실력이 진짜 금인지 장부 좀 맞춰 볼까?",
	])
	if await ask("guild", "승급전을 시작할까?", ["시작!", "준비하고 올게요"]) != 0:
		return
	if not await battle("b07"):
		return
	take_item("trade_5")
	set_tier(4)
	await say("guild", [
		"거래 성사! 오차 하나 없는 정밀한 타건... 이 실력이면 어딜 가도 본전은 뽑겠군.",
		"...잠깐, 허리에 찬 그 블랙박스. 옛날 매치장 전성기 때 쓰던 모델 아니던가? 잘 간직해 두게.",
		"약속대로 이걸 주마. 사돌 마을 트기장 결승 참가권이야.",
	])
	give_item("arena_ticket")
	await say("guild", [
		"래더가 막히고 장사도 영 시원찮았는데, 이제 좀 북적이겠어.",
		"트기장 챔피언을 이기면 백금 설원 길이 열릴 거다.",
	])
	open_boss_gate()
	unmark("guild")
