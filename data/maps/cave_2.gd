extends MapScript
## 룰렛 섬: 숫자가 돌아가는 발판을 밟으면 그 순간의 숫자가 가리키는 섬으로 날아간다


func layout() -> Array:
	return [
		"OOOOOOOOOOOOOOOOOOOOOO",
		"OOOOOOOOc!ccOOOcccc>OO",
		"OOOOOOOOc2c6OOOc0}c9OO",
		"OOOOOOOOccccOOOcc$ccOO",
		"OOOOOOOOOOOOOOOOOOOOOO",
		"OOOOOOOOOOOOOOOOOOOOOO",
		"OccccOOOccccOOOccccOOO",
		"Oc;1cOOOc37cOOOc4?cOOO",
		"<{c5cOOOccccOOOc8ccOOO",
		"OccccOOOccccOOOccccOOO",
		"OOOOOOOOOOOOOOOOOOOOOO",
	]


func base_tile() -> String:
	return "c"


func title() -> String:
	return "룰렛 섬"


func bgm() -> String:
	return "cave"


func setup() -> void:
	exit_to(at("<"), Vector2i.LEFT, "cave_1", ")")
	exit_to(at(">"), Vector2i.RIGHT, "cave_3", "{")
	pad(at("5"), [at("2"), at("3"), at("4")])
	pad(at("6"), [at("1")])
	pad(at("7"), [at("0"), at("1")], 0.9)
	pad(at("8"), [at("1")])
	pad(at("9"), [at("3")])
	chest(at("!"), "cave2_chest", {"points": 150})
	chest(at("$"), "cave2_chest_b", {"points": 100})
	sign_post(at(";"), [
		"룰렛 발판: 숫자가 계속 바뀌고, 밟는 순간의 숫자가 가리키는 섬으로 날아간다.",
		"운이 아니라 정확한 타이밍을 잡는 연습 — 마술사의 방 Ramma 승부도 마찬가지다.",
		"이 섬의 발판: 1 북쪽 섬, 2 가운데 섬, 3 동쪽 섬   /   가운데 섬: 1 출구 섬, 2 처음 섬",
	])
	sign_post(at("?"), ["꽝!", "\"속임수는 여기까지. 내 본 무대엔 기믹 대신 순수 점프스트림뿐이다.\" - 룰렛 마술사"])
