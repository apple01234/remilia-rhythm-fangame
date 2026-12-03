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
		"#7:::::{:::::::#",
		"#######<########",
	]


func base_tile() -> String:
	return ":"


func title() -> String:
	return "고철 광산 1층"


func bgm() -> String:
	return "mine"


func setup() -> void:
	pickup(at("7"), "ore_1", {"item": "ore"})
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
	sign_post(at("6"), ["바위를 노란 발판 두 개에 올리면 문이 열린다.", "바위가 막히면 광산 밖에 나갔다 오면 제자리로 돌아간다."])


func on_boulder_moved() -> void:
	if flag("mine1_gate") or not boulders_on([at("1"), at("2")]):
		return
	set_flag("mine1_gate")
	_redraw_all()
	Dialogue.toast("쿠궁... 안쪽 문이 열렸다!")
