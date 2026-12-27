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


var _victory_decor_spawned := false


func setup() -> void:
	_victory_decor_spawned = false
	person("champ", at("1"), talk_champ, Vector2i.DOWN, flag("arena_entered") and not GameState.won("b08"))
	if GameState.won("b08"):
		_spawn_victory_decor()
		place_boss_gate()
	person("arena_host", at("4"), talk_host, Vector2i.DOWN, has_item("arena_ticket") and not flag("arena_entered") and not GameState.won("b08"))
	person("challenger", at("2"), talk_challenger)
	person("villager", at("3"), talk_spectator)
	gate(at("!"), "arena_entered")
	door(Vector2i(7, 9), "town", "(", Vector2i.DOWN)


func _spawn_victory_decor() -> void:
	if _victory_decor_spawned:
		return
	_victory_decor_spawned = true
	sign_post(Vector2i(5, 3), [
		"제 12회 트기장 챔피언 기념비",
		"우승자: %s" % GameState.player_name(),
		"관중들이 지금도 그때의 결승 리플레이를 돌려 보고 있다.",
	])
	spawn("sparkle", Vector2i(4, 2), {"solid": false})
	spawn("sparkle", Vector2i(10, 2), {"solid": false})


func talk_challenger() -> void:
	if GameState.won("b12"):
		await say("challenger", [
			"{player}! 트기장 우승하더니 진짜 스칼렛 성까지 뚫어 버렸네!",
			"네 결승 리플레이 보면서 나도 Rlpha 준비 중이야. 다음 일요일엔 꼭 붙어 보고 싶다!",
		])
		return
	if GameState.won("b08"):
		await say("challenger", [
			"야, {player}! 나 진짜 그 결승 보고 소름 돋았어.",
			"저 챔피언을 꺾은 신입이 내 옆에 서 있다니... 사인 한 장만 해 주면 안 돼?",
		])
		return
	await say("challenger", [
		"8강에서 떨어졌어... 여기서부터 '레밀리아 단' Rlpha 구간이라 손 속도가 차원이 달라.",
		"챔피언이 '챔피언의 포효'로 속도와 판정을 조일 때 RUSH x3 이상 버티면 방어막까지 얻는다더라!",
	])


func talk_spectator() -> void:
	if GameState.won("b12"):
		await say("villager", [
			"래더가 다시 열리고 첫 일요일이야! 트기장 좌석이 벌써 꽉 찼다니까!",
			"그랜드 마스터 {player}의 친정 무대라고 다들 난리야!",
		])
		return
	if GameState.won("b08"):
		await say("villager", [
			"세상에, 방금 온 신입이 일요일 트기장을 씹어 먹었다며?",
			"다음 주 티켓 벌써 매진됐대. 다들 {player} 보려고 몰려온다더라!",
		])
		return
	await say("villager", [
		"일요일 트기장은 마을 최고의 구경거리지!",
		"후반 함성이 터질 때 챔피언이 풀 스로틀로 밀어붙이니까 정신 바짝 차려!",
	])


func talk_host() -> void:
	if GameState.won("b08"):
		if GameState.won("b12"):
			await say("arena_host", [
				"어이구, 트기장 챔피언에 그랜드 마스터까지 석권하신 {player} 오셨어요!",
				"래더가 다시 열려서 트기장도 역대급으로 북적이고 있어요. 언제든 무대 빛내 주세요!",
			])
		else:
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
	unmark("arena_host")
	for a in field.actors.get_children():
		if a is Actor and a.kind == "person" and a.data.get("id", "") == "champ":
			a.data["mark"] = true
			a.queue_redraw()
	_redraw_all()


func talk_champ() -> void:
	if GameState.won("b08"):
		if GameState.won("b12"):
			await say("champ", [
				"하하, 역시 내 눈이 틀리지 않았어! 트기장 챔피언이 스칼렛 성 정상까지 찍고 왔군, {player}!",
				"REMILIA도 래더를 다시 열었다면서? 다음 일요일엔 그랜드 마스터 자리 걸고 진짜 한 판 더 붙자고!",
			])
		else:
			await say("champ", [
				"아직도 귀에 울리네, {player}. 그 결승전 마지막 콤보는 진짜 예술이었어.",
				"신입인 줄 알았는데 괴물이었잖아. 다음 일요일엔 내가 도전할 차례야!",
			])
		return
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
	unmark("champ")
	unmark("arena_host")
	await Cutscene.play("arena_victory")
	await _give_reward({"option": "tough"})
	_spawn_victory_decor()
	await say("arena_host", ["새 챔피언 탄생! 백금 설원으로 가는 래더 게이트가 열렸습니다!"])
	open_boss_gate("래더 게이트에 백금 설원이 열렸다!")


func bgm() -> String:
	return "town"
