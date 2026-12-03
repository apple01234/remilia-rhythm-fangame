extends MapScript
## 탑 꼭대기: Master 승급전 b11 탑 관리자. 레엄령의 이유와 스칼렛 열쇠


func layout() -> Array:
	return [
		"wwwwwwwwwwwwww",
		"wttttttttttttw",
		"wtPttt1ttttPtw",
		"wttttttttttttw",
		"wtt2tttttt+ttw",
		"wtPttttttttPtw",
		"wtttttt{tt%ttw",
		"wwwwwww<wwwwww",
	]


func base_tile() -> String:
	return "t"


func title() -> String:
	return "탑 꼭대기"


func bgm() -> String:
	return "tower"


func setup() -> void:
	exit_to(at("<"), Vector2i.DOWN, "tower_4", "}")
	person("keeper", at("1"), talk_keeper, Vector2i.DOWN, not GameState.won("b11"))
	chest(at("2"), "tower_top_chest", {"points": 200})
	if GameState.won("b11"):
		place_gate()


func talk_keeper() -> void:
	if GameState.won("b11"):
		await say("keeper", ["스칼렛 성은 래더 게이트로 갈 수 있다. 그 열쇠로 정문을 열어라."])
		return
	await say("keeper", [
		"여기까지 온 도전자는 오랜만이군.",
		"레엄령의 이유를 알고 싶나? 이기면 알려 주지.",
		"Master 승급전이다. 진홍빛 계급장을 걸고!",
	])
	if await ask("keeper", "승급전을 시작할까?", ["시작!", "준비하고 올게요"]) != 0:
		return
	if not await battle("b11"):
		return
	set_tier(7)
	await say("keeper", [
		"...훌륭하다. 약속대로 말해 주지.",
		"레엄령 전의 래더는 엉망이었다. 이기려고 상대를 깎아내리고, 지면 화내고, 저격은 싸움이 됐지.",
		"REMILIA는 저격을 환영하던 사람이었다. 지든 이기든 웃으며 한 판 더 하던.",
		"그런데 래더에서 웃음이 사라졌다. 그래서 문을 닫은 거다.",
		"교통사고를 당하고도 웃으며 다시 올라오는 사람이 나타날 때까지.",
		"...너 같은 사람 말이다.",
		"이 스칼렛 열쇠를 가져가라. 성의 정문이 열릴 거다.",
	])
	give_item("scarlet_key")
	unmark("keeper")
	place_gate()
	Dialogue.toast("래더 게이트에 스칼렛 성이 열렸다!")
