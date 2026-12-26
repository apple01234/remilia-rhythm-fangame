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
		await Cutscene.play("throne_finale")
	else:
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
	await Cutscene.play("ending_epilogue")
	set_flag("cleared")
	await open_screen("res://scenes/ending/credits.tscn")
	if await ask("system", "클리어 기록을 저장하고 타이틀로 갈까?", ["저장하고 타이틀로", "저장 안 하고 타이틀로"]) == 0:
		await go("castle_gate", "+")
		Game.save()
	await Game.to_title()
