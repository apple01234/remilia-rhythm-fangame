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
		await say("snow", ["그랜드 마스터 {player}! 얼음판 미끄러지듯 스칼렛 성까지 한 번에 뚫어 버렸네!"])
	elif GameState.won("b09"):
		await say("snow", ["빙결 DJ의 174 BPM 순수 스트림을 뚫다니 대단해! 이제 다이아 동굴도 문제없겠어."])
	elif flag("ice_door"):
		await say("snow", [
			"얼음 문이 열렸네! 동굴 너머 빙결 DJ는 기믹 없는 174 BPM 순수 스트림 승부야.",
			"얼음 위에서 멈출 곳을 미리 읽듯, 고속 스트림도 눈을 먼저 보내야 버틸 수 있어!",
		])
	elif has_item("ice_badge"):
		await say("snow", ["빙결 배지 찾았구나! 오른쪽 위 얼음 문에 대면 스르르 녹아."])
	else:
		await say("snow", [
			"얼음 위에선 멈추고 싶은 데서 못 멈춰. 바위나 벽에 부딪혀야 서지.",
			"빙결 DJ 무대 문은 빙결 배지가 있어야 열려. 배지는 왼쪽 위 상자에 있다던데.",
			"얼음 위에서 미리 시선을 보내는 감각이 Reta 순수 스트림에도 그대로 통하니까 천천히 읽어 봐.",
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
