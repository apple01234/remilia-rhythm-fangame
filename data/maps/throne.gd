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
	else:
		place_boss_gate()


func on_enter() -> void:
	set_flag("reached_throne")


func talk_remilia() -> void:
	if not GameState.won("b12"):
		await final_battle()
		return
	await say("remilia", [
		"또 왔네, {player}? 스칼렛 성은 언제든 열려 있어.",
		"그랜드 마스터한테 저격 한 판 신청해도 되지? RE; OVER ME, 다시 쳐 볼래?",
	])
	if await ask("remilia", "왕좌에서 다시 한 판 붙어 볼래?", ["그만둔다", "다시 한 판! (Repsilon)"]) == 1:
		await say("remilia", ["좋아, 그 말 기다렸어! 이번엔 안 봐줄 거니까 각오해!"])
		if await battle("b12"):
			Game.autosave()
			await say("remilia", ["크으, 역시 진짜배기네! 언제든 또 올라와, 한 판 더 하자!"])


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
		Game.save()
	await Game.to_title()
