extends MapScript
## 얼음 들판: 미끄러지는 얼음 퍼즐. 왼쪽 위 상자의 빙결 배지로 오른쪽 위 문을 연다


func layout() -> Array:
	return [
		"^^^^^^^^^^^^^>^^",
		"^!S^IIIIIIII^?^^",
		"^^IIII^IIIIIII^^",
		"^II^IIIIIII^III^",
		"^IIIIIIIIIIIIII^",
		"^IIIIIIII^IIIII^",
		"^^IIII^IIIIII^I^",
		"^I^IIIIIII^IIII^",
		"^IIIIIIIIIIII^I^",
		"^IIII^II^IIIIII^",
		"^1SSSSS{SSSSSSS^",
		"^^^^^^^<^^^^^^^^",
	]


func base_tile() -> String:
	return "S"


func title() -> String:
	return "얼음 들판"


func bgm() -> String:
	return "snow"


func setup() -> void:
	exit_to(at("<"), Vector2i.DOWN, "snowfield_1", "}")
	exit_to(at(">"), Vector2i.UP, "snow_cave", "{")
	chest(at("!"), "ice_badge_chest", {"item": "ice_badge"})
	var lock := gate(at("?"), "ice_door")
	lock.on_interact = open_lock
	person("snow", at("1"), talk_snow)


func talk_snow() -> void:
	if GameState.won("b12"):
		await say("snow", ["{player}, 성까지 다녀왔다고? 여긴 여전히 미끄러워. 내 팔 잡아."])
	elif GameState.won("b09"):
		await say("snow", ["빙결 DJ를 이겼어? 174 BPM을 다 치고도 손이 멀쩡하네. 다음은 다이아 동굴이지?"])
	elif flag("ice_door"):
		await say("snow", [
			"문 열렸네. 동굴 지나면 빙결 DJ가 기다려. 174 BPM으로 쭉 내려와.",
			"지금 치는 데만 보고 있으면 늦어. 다음에 칠 데를 미리 봐 둬.",
		])
	elif has_item("ice_badge"):
		await say("snow", ["빙결 배지 찾았구나! 오른쪽 위 얼음 문에 대면 스르르 녹아."])
	else:
		await say("snow", [
			"얼음 위에선 멈추고 싶은 데서 못 멈춰. 바위나 벽에 부딪혀야 서지.",
			"빙결 DJ 무대 문은 빙결 배지가 있어야 열려. 배지는 왼쪽 위 상자에 있다던데.",
			"가려는 데서 어디에 부딪혀야 멈출지 먼저 봐 둬.",
		])


func open_lock() -> void:
	if flag("ice_door"):
		return
	if not has_item("ice_badge"):
		await narrate(["얼음 문에 배지 모양 홈이 파여 있다."])
		return
	set_flag("ice_door")
	_redraw_all()
	await narrate(["빙결 배지를 대자 얼음 문이 스르르 녹았다."])
