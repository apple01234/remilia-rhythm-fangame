extends MapScript
## 고철 광산 3층 (선로 창고): 바위 세 개를 발판 세 개에 올리면 반장실 계단이 열린다


func layout() -> Array:
	return [
		"#######>########",
		"#######?########",
		"#::#:::}:::#:::#",
		"#:::::2:::::::2#",
		"#:##::#::#::##:#",
		"#::::::::::1:::#",
		"#::1::#:##:#:::#",
		"#::::1:::::::2:#",
		"#3::#::{::#::4!#",
		"#######<########",
	]


func base_tile() -> String:
	return ":"


func title() -> String:
	return "고철 광산 3층"


func bgm() -> String:
	return "mine"


func setup() -> void:
	exit_to(at("<"), Vector2i.DOWN, "mine_2", "}")
	exit_to(at(">"), Vector2i.UP, "mine_boss", "{")
	for c in all_at("2"):
		plate(c)
	var plates := all_at("2")
	for c in (plates if flag("mine3_gate") else all_at("1")):
		boulder(c)
	gate(at("?"), "mine3_gate")
	spawn("sign", at("3"), {"on_interact": read_sign})
	var bro := person("mine_brother", at("4"), talk_brother, Vector2i.LEFT)
	if flag("mail_got") and not flag("mail_mine_brother"):
		bro.data["mark"] = "★"
	cub(at("!"), "mine", ["으앙, 바위 굴러가는 소리가 무서워서 여기 숨어 있었어..."])


func read_sign() -> void:
	await narrate([
		"바위 세 개를 노란 발판 세 개에 올리면 계단 문이 열린다.",
		"바위는 밀기만 할 수 있다. 한 칸씩 묵직하게 밀어 넣는 리듬이 반장실 승부의 기본이다.",
	])
	if flag("mine3_gate"):
		return
	if await ask("system", "바위가 벽 구석에 막혔다면 제자리로 되돌릴까?", ["닫기", "바위 제자리로 되돌리기"]) == 1:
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
		Dialogue.toast("바위를 제자리로 되돌렸다!")


func talk_brother() -> void:
	if flag("mail_got") and not flag("mail_mine_brother"):
		set_flag("mail_mine_brother")
		unmark("mine_brother")
		await say("mine_brother", [
			"편지? 마을에서? ...엄마한테서다!",
			"\"밥 잘 챙겨 먹고, 반장님 말 잘 듣고, 래더는 즐겁게.\" 하하, 엄마도 참.",
			"고마워. 이거 수고비야.",
		])
		give_points(50)
		await narrate(["편지를 전했다. (%d / %d)" % [mail_done(), MAIL.size()]])
		return
	if GameState.won("b12"):
		await say("mine_brother", ["래더 다시 열렸다며? 형이랑 같이 광산 쉬는 날 마을 구경 가기로 했어! 고마워, {player}!"])
	elif flag("lunch_done"):
		await say("mine_brother", [
			"아, 형 도시락 찾아 줬다며? 고마워! 덜렁이 형이 덕분에 힘냈대.",
			"위층 반장님은 '채굴 압력'만 노미스로 넘기면 분위기가 확 뒤집히니까 집중해 봐!",
		])
	elif flag("mine3_gate"):
		await say("mine_brother", ["계단 문 열었구나! 형이 광산 입구에서 도시락 찾고 있던데, 혹시 아직이면 들러 봐."])
	else:
		await say("mine_brother", [
			"형이 광산 입구에서 도시락 찾고 있지 않았어? 덜렁이라니까.",
			"바위는 먼저 오른쪽 위 발판부터 채우는 게 편해. 나머진 비밀!",
		])


func on_boulder_moved() -> void:
	if flag("mine3_gate") or not boulders_on(all_at("2")):
		return
	set_flag("mine3_gate")
	_redraw_all()
	Dialogue.toast("드르륵... 계단 문이 열렸다!")
