extends MapScript
## 스칼렛 서고: 책장 레버 네 개. 하나를 당기면 양옆 책장도 함께 바뀐다. 넷 다 켜면 왕좌로 가는 계단이 열린다

const SHELVES := ["lib_1", "lib_2", "lib_3", "lib_4"]


func layout() -> Array:
	return [
		"wwwwwwwwwwwwwwww",
		"wnnnnnnLnnnnnnnw",
		"wwwwwww?wwwwwwww",
		"wFFF}FFFFFFFFF!w",
		"wF1FF2FF3FF4FFFw",
		"wFFFFFFFFFFFFFFw",
		"wn;FFFFFFFFF6Fnw",
		"wFFFFFF{FFFFFFFw",
		"wwwwwww<wwwwwwww",
	]


func base_tile() -> String:
	return "F"


func title() -> String:
	return "스칼렛 서고"


func bgm() -> String:
	return "castle"


func setup() -> void:
	if not flag("lib_init"):
		set_flag("lib_init")
		set_flag("lib_1")
		set_flag("lib_3")
	door(Vector2i(7, 1), "throne", "{", Vector2i.UP)
	exit_to(at("<"), Vector2i.DOWN, "castle_gallery", "}")
	gate(at("?"), "library_gate")
	for i in SHELVES.size():
		var index := i
		lever(at(str(i + 1)), SHELVES[i], func(): await pull(index))
	sign_post(at(";"), [
		"펼쳐진 책: 『서고지기의 수첩』",
		"\"네 책장에 모두 불이 켜지면 왕좌의 계단이 열린다.\"",
		"\"책장 하나를 당기면 양옆 책장도 함께 뒤집힌다. 끝 책장은 옆이 하나뿐.\"",
	])
	mail_person("librarian", at("6"), [
		"아가씨(REMILIA)께서는 위층 왕좌에서 기다리고 계세요.",
		"서고 레버는 당기는 순서보다 '무엇을 당기는지'가 중요해요. 같은 레버를 두 번 당기면 제자리랍니다.",
	], [
		"저에게 편지가요? ...사돌 마을 우체부님, 이런 곳까지.",
		"\"성 밖 친구들이 레밀리아 아가씨 방송을 보면서 응원하고 있어요.\"",
		"...아가씨께 꼭 전해 드릴게요. 기뻐하실 거예요.",
	])
	cub(at("!"), "castle", ["성이 너무 커서 길을 잃었어... 책 냄새는 좋은데 무서워."])


func pull(index: int) -> void:
	if flag("library_gate"):
		return
	for j in [index - 1, index + 1]:
		if j >= 0 and j < SHELVES.size():
			set_flag(SHELVES[j], not flag(SHELVES[j]))
	_redraw_all()
	for s in SHELVES:
		if not flag(s):
			return
	set_flag("library_gate")
	_redraw_all()
	await narrate(["책장 네 개에 모두 불이 들어왔다. 왕좌로 가는 계단이 열렸다!"])
