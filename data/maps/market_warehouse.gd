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
	sign_post(at(";"), ["\"창고 정리 규칙: 상자 세 개를 발판 위에\"", "\"정리가 끝나면 금고 문이 열립니다\"", "(상자가 막히면 밖에 나갔다 오면 제자리로 돌아온다)"])
	talker("keeper_w", at("3"), [
		"조합 회관에 들어가려면 초대장이 있어야 해. 초대장은 금고 안에 있지.",
		"금고 문은 창고 정리가 끝나야 열려. 상자 세 개를 발판에 올려 줘.",
		"오른쪽 아래 발판이 제일 까다로워. 오른쪽으로 쭉 밀어야 하거든.",
	], Vector2i.LEFT)
	cub(at("&"), "market", ["금고 안이 따뜻해서 잠들었는데 문이 잠겼어..."])


func on_boulder_moved() -> void:
	if flag("warehouse_gate") or not boulders_on(all_at("2")):
		return
	set_flag("warehouse_gate")
	_redraw_all()
	Dialogue.toast("철컹! 금고 문이 열렸다!")
