extends MapScript
## 마스터의 탑 2층: 바위 두 개를 발판에 올린다


func layout() -> Array:
	return [
		"wwwwwwwwwwww",
		"wtttttLttttw",
		"wwwwww!wwwww",
		"wt1ttt}tt2tw",
		"wttwttttwttw",
		"wttt3tt4tttw",
		"wttttttttttw",
		"wtt;tt{ttttw",
		"wwwwww<wwwww",
	]


func base_tile() -> String:
	return "t"


func title() -> String:
	return "마스터의 탑 2층"


func bgm() -> String:
	return "tower"


func setup() -> void:
	door(Vector2i(6, 1), "tower_3", "{", Vector2i.UP)
	exit_to(at("<"), Vector2i.DOWN, "tower_1", "}")
	gate(at("!"), "tower2_gate")
	plate(at("1"))
	plate(at("2"))
	if flag("tower2_gate"):
		boulder(at("1"))
		boulder(at("2"))
	else:
		boulder(at("3"))
		boulder(at("4"))
	spawn("sign", at(";"), {"on_interact": read_sign})


func read_sign() -> void:
	await narrate([
		"마스터의 탑 제2시련 — 배치와 수읽기",
		"바위는 당길 수 없다. 코드잭 배치를 미리 읽듯 미는 방향을 먼저 계산하라.",
	])
	if flag("tower2_gate"):
		return
	if await ask("system", "바위가 막혔다면 제자리로 되돌릴까?", ["닫기", "바위 제자리로 되돌리기"]) == 1:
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
	if flag("tower2_gate") or not boulders_on([at("1"), at("2")]):
		return
	set_flag("tower2_gate")
	_redraw_all()
	Dialogue.toast("철문이 열렸다!")
