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
	sign_post(at(";"), ["바위는 당길 수 없다. 미는 방향을 잘 생각하라.", "막히면 아래층에 내려갔다 오면 바위가 제자리로 돌아간다."])


func on_boulder_moved() -> void:
	if flag("tower2_gate") or not boulders_on([at("1"), at("2")]):
		return
	set_flag("tower2_gate")
	_redraw_all()
	Dialogue.toast("철문이 열렸다!")
