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
	sign_post(at(";"), [
		"\"수정 미궁\"",
		"\"수정을 칠 때마다 빨강과 파랑이 바뀐다 — 180 BPM Ramma 손전환을 미리 익히는 방\"",
		"\"막히면 들어온 곳으로 나갔다 오면 처음 상태로 돌아간다\"",
	])
	person("miner_ghost", at("3"), talk_ghost)
	cub(at("!"), "cave", ["반짝이는 돌 따라갔는데 갑자기 바닥이 쑥 올라왔어!"])


func talk_ghost() -> void:
	if GameState.won("b12"):
		await say("miner_ghost", ["{player}, 자넨 여기서 성까지 갔다 왔는데 난 아직도 이 방이군. 혹시 출구가 어느 쪽이었나?"])
		return
	await say("miner_ghost", [
		"나도 한때 여기서 수정을 캤지. 길을 잃은 지가 좀 돼서 말일세.",
		"방에 들어서면 다음 문부터 보게. 무슨 색인가?",
		"빨간 문을 지나자마자 파란 문이 또 나올 수 있거든. 스위치가 어디 있는지 봐 두게.",
		"내려간 블록 위에선 수정을 칠 수 없네. 블록이 솟으면 꼼짝없이 갇힐 테니.",
	])
