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
	exit_to(at("<"), Vector2i.DOWN, "castle_library", "}")
	person("remilia", at("1"), talk_remilia, Vector2i.DOWN, not GameState.won("b12"))
	if not GameState.won("b12"):
		for c in all_at("!"):
			trigger(c, final_battle)


func talk_remilia() -> void:
	if not GameState.won("b12"):
		await final_battle()
		return
	await say("remilia", [
		"또 왔네? 한 판 더 할까?",
		"스칼렛 성은 언제든 열려 있어. 다시 도전하고 싶으면 언제든 올라와!",
	])


func final_battle() -> void:
	turn(field.player, Vector2i.UP)
	if not flag("final_talk"):
		set_flag("final_talk")
		await say("remilia", [
			"진짜 다시 올라왔네, {player}.",
			"첫날 그 교통사고 기억나? 나도 블랙박스를 몇 번이나 돌려 봤어.",
			"예전엔 지고 나면 다들 한 판 더 하자고 졸랐거든. 그게 참 좋았는데.",
			"언제부턴가 누가 이겨도 싸움만 나더라. 그래서 내가 길을 막았어.",
			"그래도 너라면 웃으면서 다시 올 것 같았어.",
		])
	await say("remilia", ["여기까지 올라왔으면 변명은 없지. 첫날 그 곡, 이번엔 제대로 쳐 봐.", "새로 편곡했어. RE; OVER ME!"])
	await narrate(["REMILIA가 판정선에 시선을 고정했다."])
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
		"진짜 뚫었네. 인정한다, 오늘 판은 네가 이겼어.",
		"이렇게 웃으면서 친 게 얼마 만이야. 이제 래더도 다시 열어야지.",
		"축하해, {player}. 오늘부터 Grand Master야!",
	])
	await Dialogue.show_lines(Cast.name_of("lion"), [
		"{player}! 해냈구나... 사돌단 애들도 다 보고 있었어.",
		"REMILIA도 웃고, 너도 웃고... 그래, 이게 우리가 찾던 래더였지.",
	], Cast.color_of("lion"), "lion", "silence")
	await say("remilia", ["다음엔 내가 저격하러 갈게. 각오해!"])
	await narrate([
		"그날 이후, 래더에는 다시 웃음소리가 돌아왔다.",
		"지는 사람도 이기는 사람도 \"한 판 더!\"를 외치는 곳으로.",
		"Show to the Remilia — 끝",
	])
	set_flag("cleared")
	await open_screen("res://scenes/ending/credits.tscn")
	if await ask("system", "클리어 기록을 저장하고 타이틀로 갈까?", ["저장하고 타이틀로", "저장 안 하고 타이틀로"]) == 0:
		Game.save()
	await Game.to_title()
