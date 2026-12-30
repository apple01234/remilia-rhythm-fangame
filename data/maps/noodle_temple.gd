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
		await say("combo_sage", ["{player}, Repsilon에선 손을 바삐 떼더니 여기선 끝까지 잘도 누르는군. 손에 힘을 빼는 법을 알았나 봐."])
		return
	if GameState.won("b13"):
		await say("combo_sage", ["{player}, 아까 그 긴 가래떡 말일세. 난 자네가 중간에 놓을 줄 알았네.", "끝을 놓는 박자까지 딱 맞더군."])
		return
	await say("combo_sage", [
		"사부님이 떡을 뽑기 시작하면 해 질 때까지도 안 끝나네.",
		"Reta를 깨고 온 사람들도 여기선 손을 한 박자씩 먼저 떼더군.",
		"끝이 판정선에 닿을 때까지 누르고 있게. 한번 놓치면 도로 잡아도 늦네.",
	])


func talk_master() -> void:
	if GameState.won("b13"):
		if GameState.won("b12"):
			await say("noodle_master", [
				"{player}, 레밀리아랑 한 판 하고 왔냐? 걔도 어젯밤 여기 왔다 갔어.",
				"야식으로 떡 한 줄만 달라더니 제일 긴 걸 집어 가더구나. 너도 한 줄 뽑아 볼 테냐?",
			])
		else:
			await say("noodle_master", [
				"{player}, 지난번에 뽑은 떡이 아직도 저기까지 늘어져 있다.",
				"한 줄 더 뽑아 볼래? 반죽은 넉넉하다.",
			])
		if await ask("noodle_master", "가래떡 한 판 더 뽑아 볼까?", ["오늘은 그만", "좋아, 다시! (Reta LN)"]) == 1:
			if await battle("b13"):
				Game.autosave()
		return
	if not Cutscene.is_seen("noodle_temple"):
		await Cutscene.play("noodle_temple")
	else:
		await say("noodle_master", [
			"거기, Reta까지 쳐 봤으면 이리 좀 와 봐라.",
			"쌀노트 칠 때처럼 톡톡 떼면 떡이 다 끊어진다. 이건 길게 가야 해.",
			"넷 중 셋은 가래떡이야. 한 손으로 잡고 다른 손도 놀리지 마라!",
		])
	if await ask("noodle_master", "Reta 롱노트 한 줄, 뽑아 볼 테냐?", ["덤벼!", "손 좀 풀고 올게"]) != 0:
		return
	if not await battle("b13"):
		return
	unmark("noodle_master")
	await say("noodle_master", [
		"이야, 봐라. 끝까지 굵기가 똑같아!",
		"{player}, 이젠 너도 가래떡 장인이라고 해도 되겠다. 자, 이거 받아라!",
	])
	give_points(200)
	open_boss_gate("가래떡 신전 클리어! 롱노트의 달인!")
