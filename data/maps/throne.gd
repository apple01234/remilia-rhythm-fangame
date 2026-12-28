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
		"{player} 님, 지금 큐 돌리셨어요?",
		"저 오늘은 그랜드 마스터 저격하러 왔는데.",
	])
	if await ask("remilia", "왕좌에서 다시 한 판 붙어 볼래?", ["그만둔다", "다시 한 판! (Repsilon)"]) == 1:
		await say("remilia", ["이번에도 RE; OVER ME로 갈게요."])
		if await battle("b12"):
			Game.autosave()
			await say("remilia", ["아니, 잠깐만. 이거 리플레이 좀 보고 갈게요."])


func final_battle() -> void:
	turn(field.player, Vector2i.UP)
	if not flag("final_talk"):
		set_flag("final_talk")
		await Cutscene.play("throne_finale")
	else:
		await say("remilia", ["아까 그 부분부터 손이 꼬이죠? 다시 가 보죠.", "RE; OVER ME. 처음부터 갈게요."])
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
	await say("lion", ["{player}, 영상 제목 정했어. ‘방장님도 곡 끝나고 치시던데’. 마을 방송 게시판에서 보자!"])
	await say("remilia", ["저도 거기 신청곡 하나 올렸어요. 사돌단 신청곡 여섯 곡만 쳐 주시면… 맨 아래에 제 게 보여요."])
	set_flag("cleared")
	await open_screen("res://scenes/ending/credits.tscn")
	if await ask("system", "클리어 기록을 저장하고 타이틀로 갈까?", ["저장하고 타이틀로", "저장 안 하고 타이틀로"]) == 0:
		Game.save()
	await Game.to_title()
