extends MapScript
## 트기장: 일요일 오픈 매치 토너먼트. 골드 승급 뒤 참가권으로 결승(b08)


func layout() -> Array:
	return [
		"wwwwwwwwwwwwwww",
		"wFFFFFFFFFFFFFw",
		"wFCCCCC1CCCCCFw",
		"wFCCCCCCCCCCCFw",
		"wnnnnnn!nnnnnnw",
		"wFnnFFFFFFFnnFw",
		"wF2FFFFFFFFF3Fw",
		"wFFFFFF4FFFFFFw",
		"wFFFFFF@FFFFFFw",
		"wwwwwwwDwwwwwww",
	]


func base_tile() -> String:
	return "F"


func title() -> String:
	return "트기장 (우승 기념관)" if GameState.won("b08") else "트기장"


func setup() -> void:
	if not GameState.won("b08"):
		person("champ", at("1"), talk_champ, Vector2i.DOWN, flag("arena_entered"))
	else:
		person("champ", at("1"), func():
			await say("champ", [
				"아직도 귀에 울리네, {player}. 그 결승전 마지막 콤보는 진짜 예술이었어.",
				"신입인 줄 알았는데 괴물이었잖아. 다음 일요일엔 내가 도전할 차례야!",
			])
		, Vector2i.DOWN)
		# 우승 축하 트로피·기념비 연출
		sign_post(Vector2i(5, 3), [
			"제 12회 트기장 챔피언 기념비",
			"우승자: %s" % GameState.player_name(),
			"관중들이 지금도 그때의 결승 리플레이를 돌려 보고 있다.",
		])
		spawn("sparkle", Vector2i(4, 2), {"solid": false})
		spawn("sparkle", Vector2i(10, 2), {"solid": false})
	person("arena_host", at("4"), talk_host, Vector2i.DOWN, has_item("arena_ticket") and not GameState.won("b08"))
	if GameState.won("b08"):
		talker("challenger", at("2"), [
			"야, {player}! 나 진짜 그 결승 보고 소름 돋았어.",
			"저 챔피언을 꺾은 신입이 내 옆에 서 있다니... 사인 한 장만 해 주면 안 돼?",
		])
		talker("villager", at("3"), [
			"세상에, 방금 온 신입이 일요일 트기장을 씹어 먹었다며?",
			"다음 주 티켓 벌써 매진됐대. 다들 {player} 보려고 몰려온다더라!",
		])
	else:
		talker("challenger", at("2"), ["8강에서 떨어졌어... 챔피언 손 속도 장난 아니야."])
		talker("villager", at("3"), ["일요일 트기장은 마을 최고의 구경거리지!"])
	gate(at("!"), "arena_entered")
	door(Vector2i(7, 9), "town", "(", Vector2i.DOWN)


func talk_host() -> void:
	if GameState.won("b08"):
		await say("arena_host", [
			"어이구, 우리 새 챔피언 {player} 오셨어요!",
			"신입이 첫 출전으로 우승컵까지 쓸어 가다니, 트기장 생기고 처음 있는 일이에요!",
		])
		return
	if not has_item("arena_ticket"):
		await say("arena_host", ["트기장에 잘 왔어! 결승은 참가권이 있어야 나갈 수 있어.", "참가권은 황금 시장 상인 조합장이 골드 티어 도전자한테 준대."])
		return
	await say("arena_host", ["참가권 확인! 예선은 서류 심사로 바로 통과야.", "무대 올라가! 챔피언이 기다리고 있어!"])
	set_flag("arena_entered")
	_redraw_all()


func talk_champ() -> void:
	if not flag("arena_entered"):
		await say("champ", ["참가권도 없이 결승 무대까지 올라오려고?"])
		return
	if not Cutscene.is_seen("arena_champ"):
		await Cutscene.play("arena_champ")
	else:
		await say("champ", ["함성 소리 들리지? 다들 오늘 결승만 기다렸다고.", "이 속도, 끝까지 버틸 수 있겠어?"])
	if await ask("champ", "준비됐어?", ["결승 시작!", "잠깐만"]) != 0:
		return
	if not await battle("b08"):
		return
	take_item("arena_ticket")
	await Cutscene.play("arena_victory")
	await _give_reward({"option": "tough"})
	await say("arena_host", ["새 챔피언 탄생! 백금 설원으로 가는 래더 게이트가 열렸습니다!"])
	await return_after_win("town")
	Dialogue.toast("래더 게이트에 백금 설원이 열렸다!")


func bgm() -> String:
	return "town"
