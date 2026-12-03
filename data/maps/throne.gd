extends MapScript
## 왕좌: 최종전 b12 REMILIA와 엔딩


func layout() -> Array:
	return [
		"XXXXXXXXXXXXXXXX",
		"XPttttttttttttPX",
		"XttttttC1CtttttX",
		"XtttttCCCCCttttX",
		"XPtttttCCCttttPX",
		"XttttttCCCtttttX",
		"XPttttt!!!ttttPX",
		"XttttttCCCtttttX",
		"XttttttCCCtttttX",
		"XttttttC{CtttttX",
		"XXXXXXXX<XXXXXXX",
	]


func base_tile() -> String:
	return "C"


func title() -> String:
	return "진홍의 왕좌"


func bgm() -> String:
	return "castle"


func setup() -> void:
	exit_to(at("<"), Vector2i.DOWN, "castle_gallery", "}")
	person("remilia", at("1"), talk_remilia, Vector2i.DOWN, not GameState.won("b12"))
	if not GameState.won("b12"):
		for c in all_at("!"):
			trigger(c, final_battle)


func talk_remilia() -> void:
	if not GameState.won("b12"):
		await final_battle()
		return
	await say("remilia", [
		"또 왔어요? 좋아요, 언제든 환영이에요.",
		"마을 자유곡 단말기에 곡을 넣어서 같이 연습해요. 저격은 언제나 환영!",
	])


func final_battle() -> void:
	turn(field.player, Vector2i.UP)
	if not flag("final_talk"):
		set_flag("final_talk")
		await say("remilia", [
			"결국 올라왔네요, {player}.",
			"첫날 교통사고 기억나요? 그날 블랙박스, 저도 매일 돌려 봤어요.",
			"레엄령을 내린 건 래더가 미워서가 아니에요.",
			"웃으면서 한 판 더 하던 래더가 그리웠거든요.",
			"그래서 기다렸어요. 지고 나서도 웃으면서 다시 올라오는 사람을.",
		])
	await say("remilia", ["그럼..."])
	await say("remilia", ["빡겜 말고 즐겜을 할게요."])
	await narrate(["(말과 달리 REMILIA의 눈빛이 진심 모드로 바뀌었다!)"])
	if not await battle("b12"):
		return
	set_tier(8)
	unmark("remilia")
	await ending()


func ending() -> void:
	for a in field.actors.get_children():
		if a is Actor and a.kind == "trigger":
			remove(a)
	await say("remilia", [
		"...하아, 하아. 졌다!",
		"정말 재밌었어요. 이렇게 웃으면서 친 게 얼마 만인지.",
		"레엄령은 오늘로 끝이에요. 래더 문을 다시 열게요.",
		"그리고 {player}. 이제 Grand Master네요. 축하해요!",
	])
	await say("lion", [
		"{player}! 해냈구나! 사돌단 다 같이 봤어!",
		"REMILIA도 웃고, 너도 웃고... 이게 우리가 원하던 래더야.",
	])
	await say("remilia", ["다음엔 제가 저격하러 갈게요. 각오해요?"])
	await narrate([
		"그날 이후, 래더에는 다시 웃음소리가 돌아왔다.",
		"지는 사람도 이기는 사람도 \"한 판 더!\"를 외치는 곳으로.",
		"레엄령 SCARLET LADDER - 끝.",
	])
	set_flag("cleared")
	await open_screen("res://scenes/ending/credits.tscn")
	if await ask("system", "클리어 데이터를 저장할까요? (이어하면 왕좌에서 시작합니다)", ["저장하고 타이틀로", "저장하지 않고 타이틀로"]) == 0:
		Game.save()
	await Game.to_title()
