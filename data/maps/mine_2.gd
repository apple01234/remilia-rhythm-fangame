extends MapScript
## 고철 광산 2층: 레버로 철문을 열어 열쇠를 찾고, 반장실 문을 연다


func layout() -> Array:
	return [
		"#######>##########",
		"#######?##########",
		"#::::::}::#::::::#",
		"#:1:::::::#::4:::#",
		"#:::::::::#::::::#",
		"#:::::::::###!####",
		"#:::::::::&::::::#",
		"#:::::::::#::2:::#",
		"#::::3::::#::::::#",
		"#:::::::::#::::::#",
		"#::::{::::########",
		"#####<############",
	]


func base_tile() -> String:
	return ":"


func title() -> String:
	return "고철 광산 2층"


func bgm() -> String:
	return "mine"


func setup() -> void:
	exit_to(at("<"), Vector2i.DOWN, "mine_1", "}")
	exit_to(at(">"), Vector2i.UP, "mine_3", "{")
	lever(at("1"), "m2_a")
	lever(at("2"), "m2_b")
	gate(at("&"), "m2_a")
	gate(at("!"), "m2_b")
	chest(at("4"), "m2_key", {"item": "mine_key"})
	var lock := gate(at("?"), "mine_door")
	lock.on_interact = open_lock
	person("miner", at("3"), talk_miner)


func talk_miner() -> void:
	if GameState.won("b12"):
		await say("miner", ["{player}, 성까지 갔다 왔어? 나야 뭐, 오늘도 여기서 철문이나 열었다 닫았다 하지."])
	elif GameState.won("b03"):
		await say("miner", ["반장님이 쉬는 시간 내내 네 얘기만 하더라. ‘채굴 압력’을 어떻게 넘겼나 보자면서."])
	elif flag("mine_door"):
		await say("miner", [
			"열렸네. 위층에선 반장님이 두 개씩 한꺼번에 내려보낼 거야.",
			"‘채굴 압력’ 땐 한 번 놓쳐도 꽤 아파. 대신 하나도 안 놓치면 체력이랑 RUSH가 같이 차.",
		])
	else:
		await say("miner", [
			"반장실 열쇠? 아까 철문 너머에서 뭐가 반짝이던데.",
			"저 레버부터 당겨 봐. 한 번 더 당기면 다시 닫히니까 조심하고.",
		])


func open_lock() -> void:
	if not has_item("mine_key"):
		await narrate(["녹슨 자물쇠가 걸려 있다. 열쇠가 필요하다."])
		return
	take_item("mine_key")
	set_flag("mine_door")
	_redraw_all()
	await narrate(["광산 열쇠로 문을 열었다."])
