extends MapScript
## 고철 광산 1층: 바위 두 개를 발판에 올리면 안쪽 문이 열린다


func layout() -> Array:
	return [
		"#######>########",
		"#######?########",
		"#::::::}:::::::#",
		"#::1::::::::2::#",
		"#::::::::::::::#",
		"#:::##::::##:::#",
		"#::::3::::4::::#",
		"#::::::::::::::#",
		"#:5::::::::::6:#",
		"#::::::{:::::::#",
		"#######<########",
	]


func base_tile() -> String:
	return ":"


func title() -> String:
	return "고철 광산 1층"


func bgm() -> String:
	return "mine"


func setup() -> void:
	exit_to(at("<"), Vector2i.DOWN, "mine_entrance", "}")
	exit_to(at(">"), Vector2i.UP, "mine_2", "{")
	plate(at("1"))
	plate(at("2"))
	if not flag("mine1_gate"):
		boulder(at("3"))
		boulder(at("4"))
	else:
		boulder(at("1"))
		boulder(at("2"))
	gate(at("?"), "mine1_gate")
	chest(at("5"), "mine1_lunch", {"item": "lunchbox"})
	spawn("sign", at("6"), {"on_interact": read_sign})


func read_sign() -> void:
	await narrate([
		"바위를 노란 발판 두 개에 올리면 문이 열린다.",
		"두 손으로 묵직하게 밀어 넣는 감각 — 안쪽 반장실의 동시치기(점프스트림) 승부도 마찬가지다.",
	])
	if flag("mine1_gate"):
		return
	if await ask("system", "바위가 구석에 막혔다면 제자리로 되돌릴까?", ["닫기", "바위 제자리로 되돌리기"]) == 1:
		var init_cells: Array[Vector2i] = [at("3"), at("4")]
		var idx := 0
		for a in field.actors.get_children():
			if a is Actor and a.kind == "boulder" and idx < init_cells.size():
				a.cell = init_cells[idx]
				idx += 1
		if Field.pos_to_cell(field.player.position) in init_cells:
			field.player.reset_to(at("{"), Vector2i.UP)
		_redraw_all()
		Game.play_sfx("puzzle_ok", -3.0)
		Dialogue.toast("바위를 제자리로 되돌렸다!")


func on_boulder_moved() -> void:
	if flag("mine1_gate") or not boulders_on([at("1"), at("2")]):
		return
	set_flag("mine1_gate")
	_redraw_all()
	Dialogue.toast("쿠궁... 안쪽 문이 열렸다!")
