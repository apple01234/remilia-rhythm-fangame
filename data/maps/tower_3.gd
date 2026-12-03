extends MapScript
## 마스터의 탑 3층: 수정 스위치로 빨강/파랑 블록을 바꿔 가며 올라간다


func layout() -> Array:
	return [
		"wwwwwwwwwwwwww",
		"wtttttL}tttttw",
		"wwwwww?wwwwwww",
		"wttt1tttttt2tw",
		"wttttttttttttw",
		"wwwww&wwwwwwww",
		"wttttttttttttw",
		"wtt3tt{tttt;tw",
		"wwwwww<wwwwwww",
	]


func base_tile() -> String:
	return "t"


func title() -> String:
	return "마스터의 탑 3층"


func bgm() -> String:
	return "tower"


func setup() -> void:
	GameState.set_var("toggle", 0)
	door(Vector2i(6, 1), "tower_4", "{", Vector2i.UP)
	exit_to(at("<"), Vector2i.DOWN, "tower_2", "}")
	block(at("?"), "blue")
	block(at("&"), "red")
	crystal(at("1"))
	crystal(at("3"))
	chest(at("2"), "tower3_chest", {"option": "heal"})
	sign_post(at(";"), ["\"빨강이 서면 파랑이 눕고, 파랑이 서면 빨강이 눕는다\""])
