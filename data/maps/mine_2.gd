extends MapScript
## 고철 광산 2층: 레버로 철문을 열어 열쇠를 찾고, 반장실 문을 연다


func layout() -> Array:
	return [
		"#######>##########",
		"#######?##########",
		"#::::::}::#::::::#",
		"#:1:::::::#::4:::#",
		"#:::::::::#:::::5#",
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
	pickup(at("5"), "ore_2", {"item": "ore"})
	exit_to(at("<"), Vector2i.DOWN, "mine_1", "}")
	exit_to(at(">"), Vector2i.UP, "mine_3", "{")
	lever(at("1"), "m2_a")
	lever(at("2"), "m2_b")
	gate(at("&"), "m2_a")
	gate(at("!"), "m2_b")
	chest(at("4"), "m2_key", {"item": "mine_key"})
	var lock := gate(at("?"), "mine_door")
	lock.on_interact = open_lock
	talker("miner", at("3"), ["반장님 방 문은 잠겨 있어. 열쇠는 철문 너머 어딘가에...", "레버를 당기면 철문이 열리고, 다시 당기면 닫혀."])


func open_lock() -> void:
	if not has_item("mine_key"):
		await narrate(["녹슨 자물쇠가 걸려 있다. 열쇠가 필요하다."])
		return
	take_item("mine_key")
	set_flag("mine_door")
	_redraw_all()
	await narrate(["광산 열쇠로 문을 열었다."])
