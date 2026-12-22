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
	return "트기장"


func setup() -> void:
	if not GameState.won("b08"):
		person("champ", at("1"), talk_champ, Vector2i.DOWN, flag("arena_entered"))
	else:
		talker("champ", at("1"), ["다음 일요일엔 내가 이긴다! ...아마도."])
	person("arena_host", at("4"), talk_host, Vector2i.DOWN, has_item("arena_ticket") and not GameState.won("b08"))
	talker("challenger", at("2"), ["8강에서 떨어졌어... 챔피언은 진짜 괴물이야."])
	talker("villager", at("3"), ["일요일 트기장은 마을 최고의 구경거리지!"])
	gate(at("!"), "arena_entered")
	door(Vector2i(7, 9), "town", "(", Vector2i.DOWN)


func talk_host() -> void:
	if GameState.won("b08"):
		await say("arena_host", ["새 챔피언 {player}! 트기장의 역사에 이름이 남았어요!"])
		return
	if not has_item("arena_ticket"):
		await say("arena_host", ["트기장에 오신 걸 환영합니다! 결승은 참가권이 있어야 나갈 수 있어요.", "참가권은 황금 시장 상인 조합장이 골드 티어 도전자에게 준다던데요?"])
		return
	await say("arena_host", ["참가권 확인했습니다! 예선은 서류 심사로 통과!", "바로 결승입니다! 챔피언에게 가세요!"])
	set_flag("arena_entered")
	_redraw_all()


func talk_champ() -> void:
	if not flag("arena_entered"):
		await say("champ", ["참가권도 없이 결승 무대에 올라오려고?"])
		return
	await say("champ", ["저 함성 들리지? 다들 오늘 결승만 기다렸다고!", "이 속도, 끝까지 따라올 수 있겠어?"])
	if await ask("champ", "준비됐어?", ["결승 시작!", "잠깐만"]) != 0:
		return
	if not await battle("b08"):
		return
	take_item("arena_ticket")
	await say("champ", ["멋지다! 나도 이런 판을 기다렸어.", "이 트로피는 네 거야. 그리고 이것도."])
	await _give_reward({"option": "tough"})
	await say("arena_host", ["새 챔피언 탄생! 백금 설원으로 가는 래더 게이트가 열렸습니다!"])
	Dialogue.toast("래더 게이트에 백금 설원이 열렸다!")


func bgm() -> String:
	return "town"
