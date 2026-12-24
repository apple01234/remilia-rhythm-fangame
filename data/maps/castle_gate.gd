extends MapScript
## 스칼렛 성 정문 (Grand Master 지역 1): 스칼렛 열쇠로 정문을 연다


func layout() -> Array:
	return [
		"XXXXXXXXXXXXXXXXXX",
		"XXXXXXXXDXXXXXXXXX",
		"X.......?........X",
		"X.......}........X",
		"X..,....C.....,..X",
		"X..T....C....T...X",
		"X..1....C......!.X",
		"X.......C........X",
		"X..%....C...;....X",
		"X..+....C........X",
		"XXXXXXXXXXXXXXXXXX",
	]


func title() -> String:
	return "스칼렛 성 (Grand Master)"


func bgm() -> String:
	return "castle"


func setup() -> void:
	door(Vector2i(8, 1), "castle_hall", "{", Vector2i.UP)
	place_gate()
	var lock := gate(at("?"), "castle_open")
	lock.on_interact = open_gate
	person("maid", at("1"), talk_maid)
	chest(at("!"), "castle_gate_chest", {"points": 200})
	sign_post(at(";"), ["스칼렛 성", "진홍빛 달 아래, 래더의 정상."])
	person("dealer", Vector2i(14, 8), func():
		await say("dealer", ["여기까지 올라오다니 대단한데? 스칼렛 성 한정 코트랑 네온 노트 구경하고 가."])
		await open_skin_shop("castle")
	, Vector2i.LEFT)


func open_gate() -> void:
	if flag("castle_open"):
		return
	if not has_item("scarlet_key"):
		await narrate(["거대한 정문이 굳게 닫혀 있다. 진홍빛 열쇠 구멍이 보인다."])
		return
	set_flag("castle_open")
	_redraw_all()
	await narrate(["스칼렛 열쇠를 꽂자 정문이 무겁게 열렸다."])


func talk_maid() -> void:
	if GameState.won("b12"):
		await say("maid", ["아가씨가 요즘 래더에서 자주 웃으세요. 고마워요."])
		return
	await say("maid", [
		"어서 오세요, 도전자님. 아가씨께서 기다리고 계십니다.",
		"성 안은 조금 복잡하답니다. 홀의 레버는 달의 노래를 따라 당기세요.",
	])
