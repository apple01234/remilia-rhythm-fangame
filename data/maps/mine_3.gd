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
	cub(at("!"), "mine", ["바위가 막 쿵쿵 굴러오잖아. 그래서 숨었어."])


func read_sign() -> void:
	await narrate([
		"바위 세 개를 노란 발판 세 개에 올리면 계단 문이 열린다.",
		"바위는 밀 수만 있다. 구석에 끼면 표지판에서 되돌리자.",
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
			"나한테 편지가 왔다고? 아, 엄마 글씨다!",
			"\"밥 잘 챙겨 먹고, 반장님 말 잘 듣고, 래더는 즐겁게.\" 하하, 엄마도 참.",
			"고마워. 이거 수고비야.",
		])
		give_points(50)
		await narrate(["편지를 전했다. (%d / %d)" % [mail_done(), MAIL.size()]])
		return
	if GameState.won("b12"):
		await say("mine_brother", ["{player}, 래더 다시 열렸다며? 형이랑 쉬는 날 마을에 가기로 했어. 이번엔 도시락 내가 챙겨야지."])
	elif flag("lunch_done"):
		await say("mine_brother", [
			"형 도시락 찾아 줬다며? 어쩐지 점심때 내 걸 안 뺏어 먹더라. 고마워!",
			"위층에선 ‘채굴 압력’ 때 한 번만 꾹 참고 버텨 봐. 하나도 안 놓치면 체력이 차거든.",
		])
	elif flag("mine3_gate"):
		await say("mine_brother", ["계단 열렸네! 참, 입구에서 우리 형 봤어? 또 도시락을 잃어버렸나 봐."])
	else:
		await say("mine_brother", [
			"우리 형 또 도시락 찾지? 어디다 뒀는지 매일 까먹는다니까.",
			"여기 바위는 오른쪽 위부터 채우면 쉬워. 나머진 직접 해 봐!",
		])


func on_boulder_moved() -> void:
	if flag("mine3_gate") or not boulders_on(all_at("2")):
		return
	set_flag("mine3_gate")
	_redraw_all()
	Dialogue.toast("드르륵... 계단 문이 열렸다!")
