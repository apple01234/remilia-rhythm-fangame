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
		"제12회 트기장 챔피언 기념비",
		"우승자: %s" % GameState.player_name(),
		"관중들이 지금도 그때의 결승 리플레이를 돌려 보고 있다.",
	])
	spawn("sparkle", Vector2i(4, 2), {"solid": false})
	spawn("sparkle", Vector2i(10, 2), {"solid": false})


func talk_challenger() -> void:
	if GameState.won("b12"):
		await say("challenger", [
			"{player}, 그날 결승 영상 아직도 보고 있어. 네가 성까지 갔다 오는 동안 말이야.",
			"연타만 넘기면 나도 Rlpha 할 만하거든. 다음 일요일에 붙자!",
		])
		return
	if GameState.won("b08"):
		await say("challenger", [
			"야, {player}! 아까 마지막에 관중석에서 혼자 벌떡 일어난 거 봤어?",
			"그거 나야. 혹시 여기 내 참가권에 사인 좀 해 줄래?",
		])
		return
	await say("challenger", [
		"난 8강에서 떨어졌어. Rlpha부터는 연타가 끝나질 않더라.",
		"‘챔피언의 포효’ 때 빨라지잖아. 그거 끝날 때 RUSH가 x3 이상이면 방어막 하나 생겨. 난 x2에서 끝났어.",
	])


func talk_spectator() -> void:
	if GameState.won("b12"):
		await say("villager", [
			"래더 열리고 첫 일요일이라 일찍 왔거든? 근데도 자리가 없어.",
			"다들 그랜드 마스터가 처음 우승한 데서 직접 보겠다고 말이야.",
		])
		return
	if GameState.won("b08"):
		await say("villager", [
			"나 표 한 장 남는 거 친구 줬거든. 그 친구가 신입이 우승하는 걸 맨 앞에서 봤대.",
			"다음 주는 내가 가려고 했더니 벌써 매진이래. {player}, 너 또 나온다고 소문났던데?",
		])
		return
	await say("villager", [
		"일요일마다 여기 오는 맛에 한 주 버틴다니까.",
		"함성 커지면 귀 좀 막아. 챔피언이 거기서 속도를 확 올리거든.",
	])


func talk_host() -> void:
	if GameState.won("b08"):
		if GameState.won("b12"):
			await say("arena_host", [
				"여러분, 지금 입구를 봐 주십시오! 트기장 챔피언이자 그랜드 마스터, {player} 님입니다!",
				"아, 마이크 켜져 있었네요. 죄송합니다. 워낙 다들 기다리셔서요.",
			])
		else:
			await say("arena_host", [
				"자, 오늘의 주인공을 다시 모셨습니다. 새 챔피언 {player} 님!",
				"첫 출전에 우승까지! 제가 이 마이크를 잡고 이런 날은 처음입니다.",
			])
		return
	if not has_item("arena_ticket"):
		await say("arena_host", ["일요일 트기장에 오신 걸 환영합니다! 결승 참가권 좀 보여 주시겠어요?", "아직 없으시면 황금 시장에서 골드로 승급하세요. 상인 조합장님이 발급해 드립니다."])
		return
	await say("arena_host", ["참가권 확인했습니다. 예선은 서류 심사로 통과하셨고요.", "자, 무대 위로 올라가 주세요! 챔피언이 기다립니다!"])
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
				"{player}, 레밀리아도 그 연타에 당했어? 난 아직도 그게 안 되던데.",
				"래더 열렸다며. 다음 일요일까지 기다릴 것 없이 한 판 붙자.",
			])
		else:
			await say("champ", [
				"{player}, 나 그날 영상에서 네 손만 보고 있거든.",
				"딱 한 군데를 모르겠어. 마지막에 어느 손부터 쳤어?",
			])
		return
	if not flag("arena_entered"):
		await say("champ", ["참가권도 없이 결승 무대까지 올라오려고?"])
		return
	if not Cutscene.is_seen("arena_champ"):
		await Cutscene.play("arena_champ")
	else:
		await say("champ", ["이번엔 연타부터 잘 봐.", "아까처럼 칠 거라고 생각하지 마."])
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
