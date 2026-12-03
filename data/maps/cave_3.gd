extends MapScript
## 수정 미궁: 다섯 방을 빨강/파랑 블록이 가른다. 수정 스위치를 칠 순서를 찾아 반대편으로


func layout() -> Array:
	return [
		"######################",
		"#;cc#c1c#ccc#c!c#cccc#",
		"#c3c#ccc#ccc#ccc#cccc#",
		"#ccc&ccc?ccc#ccc#cccc#",
		"<{cc#ccc#ccc&ccc#c?c}>",
		"#ccc#ccc#cc1#1cc?cccc#",
		"#c1c&ccc?1&c?&cc#cccc#",
		"#ccc#ccc#ccc#ccc#cccc#",
		"######################",
	]


func base_tile() -> String:
	return "c"


func title() -> String:
	return "수정 미궁"


func bgm() -> String:
	return "cave"


func setup() -> void:
	GameState.set_var("toggle", 0)
	exit_to(at("<"), Vector2i.LEFT, "cave_2", "}")
	exit_to(at(">"), Vector2i.RIGHT, "cave_boss", "{")
	for c in all_at("1"):
		crystal(c)
	for c in all_at("&"):
		block(c, "red")
	for c in all_at("?"):
		block(c, "blue")
	sign_post(at(";"), ["\"수정 미궁\"", "\"수정을 칠 때마다 빨강과 파랑이 바뀐다\"", "\"막히면 들어온 곳으로 나갔다 오면 처음 상태로 돌아간다\""])
	talker("miner_ghost", at("3"), [
		"나는 이 미궁에서 수정을 캐던 광부야. 길을 잃은 지 좀 됐지...",
		"요령을 알려 줄게. 한 방에 들어가면, 다음 방 문이 무슨 색인지 먼저 봐.",
		"그리고 그 색을 내리려면 지금 방에서 수정을 쳐야 하는지 생각해.",
		"내려간 블록 위에 서서는 수정을 칠 수 없어. 블록이 올라오면 갇히니까.",
	])
	cub(at("!"), "cave", ["반짝반짝 수정 따라왔는데 블록이 쾅 올라왔어..."])
