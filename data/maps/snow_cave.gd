extends MapScript
## 얼음 동굴: 미끄러지는 얼음 미로를 지나 빙결 DJ 무대로


func layout() -> Array:
	return [
		"^^^^^^^^^>^^^^^^^^",
		"^I^I^II^I}^IIII^I^",
		"^^IIIIIIIIIIIII^I^",
		"^III^IIIIIIIII^I^^",
		"^IIIIIIII^IIIIIII^",
		"^^IIII!I^IIII^III^",
		"^IIII^IIII^IIIIII^",
		"^IIII^IIIIIIII^II^",
		"^IIIIII^IIIIIIII^^",
		"^III^IIIIIIIIIII^^",
		"^3SSSSSSS{SSSS5S4^",
		"^^^^^^^^^<^^^^^^^^",
	]


func base_tile() -> String:
	return "S"


func title() -> String:
	return "얼음 동굴"


func bgm() -> String:
	return "snow"


func setup() -> void:
	clue_npc("snowman", at("5"), "snowman", "snowman_c", ["눈사람 모자 속에 쪽지가 있다.", "\"찾았다! 셋. 얼음 동굴까지 오다니 대단해!\""], ["눈사람이다. 코가 당근이 아니라 솔방울이다."])
	exit_to(at("<"), Vector2i.DOWN, "snowfield_2", Vector2i(13, 1))
	exit_to(at(">"), Vector2i.UP, "ice_stage", "{")
	sign_post(at("4"), ["\"빙결 DJ 무대 ↑\"", "\"얼음 위에선 멈출 곳을 먼저 찾을 것\""])
	mail_person("hermit", at("3"), [
		"얼음 동굴에 혼자 산 지 십 년... 래더 소식은 바람이 전해 주지.",
		"출구는 바로 위인데, 곧장 올라가면 절대 못 가. 왼쪽으로 돌아가 봐.",
	], [
		"나한테 편지? ...마을의 옛 친구구나.",
		"\"요즘 마을에 사돌단이라는 애들이 래더를 다시 즐겁게 만들고 있어. 한번 내려와.\"",
		"...그래, 이번 겨울이 끝나면 내려가 볼까. 고맙네.",
	], Vector2i.RIGHT)
	cub(at("!"), "snow", ["미끄러지다 보니 여기까지 왔어... 무서웠어!"])
