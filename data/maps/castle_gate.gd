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
		if GameState.won("b12"):
			await say("dealer", ["{player}, 그랜드 마스터가 됐으니 코트 한 벌 어때? 여기서만 파는 네온 노트도 있어."])
		else:
			await say("dealer", ["성 안에 들어가기 전에 잠깐만! 스칼렛 성 한정 코트랑 네온 노트, 구경은 공짜야."])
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
		await say("maid", ["{player} 님, 요즘은 문밖까지 방장님 웃음소리가 들려요. 덕분입니다."])
	else:
		await say("maid", [
			"어서 오세요, 도전자님. 방장님께서 기다리고 계십니다.",
			"홀에 있는 레버는 ‘달의 노래’에 맞춰 당겨 주세요. 길이 조금 복잡하거든요.",
		])
	if flag("reached_throne"):
		if await ask("maid", "왕좌까지 길을 여셨군요. 지름길로 바로 모셔다 드릴까요?", ["걸어간다", "진홍의 왕좌로 바로 이동"]) == 1:
			await go("throne", "{", Vector2i.UP)
