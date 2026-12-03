extends MapScript
## 스칼렛 성 정문 (Grand Master 지역 1): 스칼렛 열쇠로 정문을 연다


func layout() -> Array:
	return [
		"XXXXXXXXXXXXXXXXXX",
		"XXXXXXXXDXXXXXXXXX",
		"X.......?........X",
		"X.......}......2.X",
		"X..,....C.....,..X",
		"X..T....C....T...X",
		"X..1....C......!.X",
		"X.......C........X",
		"X..%....C...;....X",
		"X..+....C.......3X",
		"XXXXXXXXXXXXXXXXXX",
	]


func title() -> String:
	return "스칼렛 성 (Grand Master)"


func bgm() -> String:
	return "castle"


func setup() -> void:
	person("maid", at("2"), talk_ribbon_maid, Vector2i.DOWN, not Errands.done("ribbon"))
	pickup(at("3"), "ribbon_1", {"item": "ribbon"})
	door(Vector2i(8, 1), "castle_hall", "{", Vector2i.UP)
	place_gate()
	var lock := gate(at("?"), "castle_open")
	lock.on_interact = open_gate
	person("maid", at("1"), talk_maid)
	chest(at("!"), "castle_gate_chest", {"points": 200})
	sign_post(at(";"), ["스칼렛 성", "진홍빛 달 아래, 래더의 정상."])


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


## 의뢰: 메이드의 리본 (성 앞뜰, 홀, 회랑에 하나씩)
func talk_ribbon_maid() -> void:
	if Errands.done("ribbon"):
		await say("maid", ["리본을 매니 마음이 놓여요. 아가씨께서 '단정하구나' 하셨답니다."])
		return
	if not Errands.started("ribbon"):
		await say("maid", [
			"어머, 손님이시네요. 실례지만... 혹시 진홍 리본을 못 보셨나요?",
			"아가씨 방송 준비를 돕다가 바쁘게 뛰어다니는 바람에 세 개나 떨어뜨렸어요.",
			"이 앞뜰, 홀, 회랑 어딘가에 있을 거예요. 찾아 주시면 사례할게요.",
		])
		await start_errand("ribbon")
	var n: int = GameState.items.get("ribbon", 0)
	if n < 3:
		await say("maid", ["지금 %d개요? 앞뜰, 홀, 회랑을 잘 봐 주세요." % n])
		return
	take_item("ribbon", 3)
	unmark("maid")
	await say("maid", ["세 개 다! 고마워요. 이걸로 아가씨 앞에 단정하게 설 수 있겠어요.", "얼마 안 되지만 받아 주세요."])
	await finish_errand("ribbon", 200)
