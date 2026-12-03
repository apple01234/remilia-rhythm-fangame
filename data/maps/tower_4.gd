extends MapScript
## 마스터의 탑 4층: 레버로 철문을 열고 룰렛 발판으로 낭떠러지를 건넌다


func layout() -> Array:
	return [
		"wwwwwwwwwwwwwwww",
		"wttttttL}ttttttw",
		"wt62tttttttt3ttw",
		"wOOOOOOOOOOOOOOw",
		"wttttttwtttttttw",
		"wtt5ttt!ttt1tttw",
		"wttttttwtttttttw",
		"wttttttwttt;tttw",
		"wtt4tttwtt{ttttw",
		"wwwwwwwwww<wwwww",
	]


func base_tile() -> String:
	return "t"


func title() -> String:
	return "마스터의 탑 4층"


func bgm() -> String:
	return "tower"


func setup() -> void:
	door(Vector2i(7, 1), "tower_top", "{", Vector2i.UP)
	exit_to(at("<"), Vector2i.DOWN, "tower_3", "}")
	lever(at("1"), "tower4_lever")
	gate(at("!"), "tower4_lever")
	pad(at("5"), [at("2"), at("4")], 0.8)
	pad(at("6"), [at("4")])
	chest(at("3"), "tower4_chest", {"points": 200})
	sign_post(at(";"), ["발판 1: 위층 계단 쪽   발판 2: 이 방 왼쪽 아래"])
