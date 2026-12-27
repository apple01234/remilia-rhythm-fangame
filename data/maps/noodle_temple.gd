extends MapScript
## 가래떡 신전 (Reta LN): Reta 이후 롱노트(국수/가래떡) 도배 테마 챕터 (b13)


func layout() -> Array:
	return [
		"wwwwwwwwwwwwwww",
		"wFF*FFFCFFF*FFw",
		"wFFFFFCCCFFFFFw",
		"wFF*FFF1FFF*FFw",
		"wFFFFFFCFFFFFFw",
		"wF!FFFFCFFFF3Fw",
		"wF%FFFFCFFFFFFw",
		"wF+FF2FCFFFFFFw",
		"wFFFFFF@FFFFFFw",
		"wwwwwwwDwwwwwww",
	]


func base_tile() -> String:
	return "F"


func title() -> String:
	return "가래떡 신전 (Reta LN)"


func bgm() -> String:
	return "tower"


func setup() -> void:
	place_gate()
	door(Vector2i(7, 9), "cave_1", "(", Vector2i.DOWN)
	chest(at("!"), "noodle_chest", {"points": 180})
	sign_post(at("3"), [
		"가래떡 신전 — 롱노트 도배의 성지",
		"Reta 이상 일반 맵은 순수 쌀노트(Rice) 중심이지만,",
		"이곳만큼은 처음부터 끝까지 길쭉한 가래떡(LN) 밭이다!",
		"목표 정확도 88%를 넘기면 통과. 손가락 쥐 나기 전에 숨 골라라.",
	])
	person("combo_sage", at("2"), talk_disciple, Vector2i.RIGHT)
	var master := person("noodle_master", at("1"), talk_master, Vector2i.DOWN)
	if not GameState.won("b13"):
		master.data["mark"] = "★"
	if GameState.won("b13"):
		place_boss_gate()


func talk_disciple() -> void:
	if GameState.won("b12") and GameState.won("b13"):
		await say("combo_sage", ["쌀노트의 정점 Repsilon에 가래떡 신전까지 정복하다니... {player}, 넌 진짜 4키의 달인이야."])
		return
	if GameState.won("b13"):
		await say("combo_sage", ["아니 {player}, 그 가래떡 뭉치를 씹지도 않고 삼켜 버리다니...", "이제 손가락에 떡 반죽 냄새 배었겠네. 대단하다."])
		return
	await say("combo_sage", [
		"여긴 사부님이 평생 뽑아 둔 가래떡(롱노트)이 쌓여 있는 신전이야.",
		"Reta 깬 애들도 여기 오면 릴리즈 타이밍 놓쳐서 다 퍼져.",
		"괜히 뗐다가 다시 잡으려 하지 말고, 끝까지 진득하게 눌러!",
	])


func talk_master() -> void:
	if GameState.won("b13"):
		if GameState.won("b12"):
			await say("noodle_master", [
				"크하하! 스칼렛 성의 REMILIA까지 뚫고 다시 찾아왔구나, {player}!",
				"어제는 REMILIA 녀석도 야식으로 떡 한 줄 몰래 뜯어 가더구먼. 자, 그랜드 마스터 손맛으로 한 판 더 뽑아 볼 텐가?",
			])
		else:
			await say("noodle_master", [
				"허허... {player}, 네 손가락은 참 쫄깃하구나.",
				"또 가래떡 맛보고 싶으면 언제든 덤벼. 이 신전 떡은 안 식는다.",
			])
		if await ask("noodle_master", "가래떡 한 판 더 뽑아 볼까?", ["오늘은 그만", "좋아, 다시! (Reta LN)"]) == 1:
			if await battle("b13"):
				Game.autosave()
		return
	if not Cutscene.is_seen("noodle_temple"):
		await Cutscene.play("noodle_temple")
	else:
		await say("noodle_master", [
			"어이, 거기 Reta 맛 좀 본 신입.",
			"쌀노트만 두드리다 보면 손끝이 뻣뻣해진다. 진짜 4키의 멋은 '길게 끄는 맛'이지.",
			"내가 뽑은 쫄깃한 가래떡 보따리(LN 75%↑), 끝까지 안 끊고 버텨 봐라!",
		])
	if await ask("noodle_master", "가래떡 신전 시험(b13 · Reta LN), 받아 볼래?", ["덤벼!", "손 좀 풀고 올게"]) != 0:
		return
	if not await battle("b13"):
		return
	unmark("noodle_master")
	await say("noodle_master", [
		"크하! 내 평생 이렇게 깔끔하게 떡을 썰어 버리는 녀석은 처음 봤다!",
		"이제 가래떡 장인 칭호는 네 거다, {player}. 이거 챙겨 가!",
	])
	give_points(200)
	open_boss_gate("가래떡 신전 클리어! 롱노트의 달인!")
