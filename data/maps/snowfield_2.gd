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
		"^1SSSSS{SSSSSS2^",
		"^^^^^^^<^^^^^^^^",
	]


func base_tile() -> String:
	return "S"


func title() -> String:
	return "얼음 들판"


func bgm() -> String:
	return "snow"


func setup() -> void:
	clue_npc("snowman", at("2"), "snowman", "snowman_b", ["눈사람 모자 속에 쪽지가 있다.", "\"찾았다! 둘\""], ["눈사람이다. 코가 당근이 아니라 솔방울이다."])
	exit_to(at("<"), Vector2i.DOWN, "snowfield_1", "}")
	exit_to(at(">"), Vector2i.UP, "snow_cave", "{")
	chest(at("!"), "ice_badge_chest", {"item": "ice_badge"})
	var lock := gate(at("?"), "ice_door")
	lock.on_interact = open_lock
	talker("snow", at("1"), [
		"얼음 위에선 멈추고 싶은 데서 못 멈춰. 바위나 벽에 부딪혀야 서지.",
		"빙결 DJ 무대 문은 빙결 배지가 있어야 열려. 배지는 왼쪽 위 상자에 있다던데.",
		"길이 꼬이면 아래 눈밭으로 돌아와서 다시 생각해 봐.",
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
