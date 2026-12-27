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
		await say("miner", ["스칼렛 성까지 뚫었다고? 광산 2층 철문 열던 게 엊그제 같은데 대단해, {player}!"])
	elif GameState.won("b03"):
		await say("miner", ["반장님의 '채굴 압력'을 버텨 냈다면서? 그 양반이 인정했으면 진짜 실력자지!"])
	elif flag("mine_door"):
		await say("miner", [
			"문이 열렸네! 위층 반장님은 묵직한 동시치기(점프스트림)가 특기야.",
			"'채굴 압력' 구간엔 한 번 놓칠 때마다 충격이 크지만, 노미스로 버티면 체력이랑 RUSH가 확 살아난대!",
		])
	else:
		await say("miner", [
			"반장님 방 문은 잠겨 있어. 열쇠는 철문 너머 어딘가에...",
			"레버를 당기면 철문이 열리고, 다시 당기면 닫혀. 반장님의 '채굴 압력' 맞서기 전에 손 잘 풀어 둬!",
		])


func open_lock() -> void:
	if not has_item("mine_key"):
		await narrate(["녹슨 자물쇠가 걸려 있다. 열쇠가 필요하다."])
		return
	take_item("mine_key")
	set_flag("mine_door")
	_redraw_all()
	await narrate(["광산 열쇠로 문을 열었다."])
