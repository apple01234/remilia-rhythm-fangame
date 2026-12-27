extends MapScript
## 황금 시장 창고: 나무 상자 세 개를 발판에 올리면 안쪽 금고 문이 열리고, 조합 초대장이 있다


func layout() -> Array:
	return [
		"wwwwwwwwwwwwwwww",
		"wFFFFFwFFFFwFF$w",
		"wF2FFFFnFFFwFFFw",
		"wFFFn1FFF1F?FF&w",
		"wF1FFFnFFFFwwwww",
		"wFFnFFFF2FFFFF2w",
		"w{F;FwFFFFFFnF3w",
		"w<wwwwwwwwwwwwww",
	]


func base_tile() -> String:
	return "F"


func title() -> String:
	return "황금 시장 창고"


func bgm() -> String:
	return "market"


func setup() -> void:
	exit_to(at("<"), Vector2i.DOWN, "market", ")")
	for c in all_at("2"):
		plate(c)
	for c in (all_at("2") if flag("warehouse_gate") else all_at("1")):
		boulder(c)
	gate(at("?"), "warehouse_gate")
	chest(at("$"), "warehouse_invite", {"item": "guild_invite"})
	spawn("sign", at(";"), {"on_interact": read_sign})
	person("keeper_w", at("3"), talk_keeper_w, Vector2i.LEFT)
	cub(at("&"), "market", ["금고 안이 따뜻해서 잠들었는데 문이 잠겼어..."])


func read_sign() -> void:
	await narrate([
		"\"창고 정리 규칙: 상자 세 개를 발판 위에\"",
		"\"정리가 끝나면 금고 문이 열립니다 — 장부를 맞추듯 빈틈없는 코드잭 감각으로!\"",
	])
	if flag("warehouse_gate"):
		return
	if await ask("system", "상자가 막혔다면 제자리로 되돌릴까?", ["닫기", "바위 제자리로 되돌리기"]) == 1:
		var init_cells: Array = all_at("1")
		var idx := 0
		for a in field.actors.get_children():
			if a is Actor and a.kind == "boulder" and idx < init_cells.size():
				a.cell = init_cells[idx]
				idx += 1
		if Field.pos_to_cell(field.player.position) in init_cells:
			field.player.reset_to(at("{"), Vector2i.UP)
		_redraw_all()
		Game.play_sfx("puzzle_ok", -3.0)
		Dialogue.toast("상자를 제자리로 되돌렸다!")


func talk_keeper_w() -> void:
	if GameState.won("b12"):
		await say("keeper_w", ["래더가 다시 열리니까 창고에 물건이 쉴 새 없이 들어와! 기분 좋은 바쁨이야, {player}."])
	elif flag("warehouse_gate"):
		await say("keeper_w", [
			"정리 깔끔하네! 금고 속 초대장을 들고 조합 회관으로 가 봐.",
			"조합장님은 경매 망치 두드리듯 몰아치는 코드잭과 '황금 호가' 정밀 감정이 장기니까 단단히 준비해!",
		])
	else:
		await say("keeper_w", [
			"조합 회관에 들어가려면 초대장이 있어야 해. 초대장은 금고 안에 있지.",
			"금고 문은 창고 정리가 끝나야 열려. 상자 세 개를 발판에 올려 줘.",
			"오른쪽 아래 발판이 제일 까다로워. 막히면 입구 표지판에서 바로 제자리로 되돌릴 수 있어.",
		])


func on_boulder_moved() -> void:
	if flag("warehouse_gate") or not boulders_on(all_at("2")):
		return
	set_flag("warehouse_gate")
	_redraw_all()
	Dialogue.toast("철컹! 금고 문이 열렸다!")
