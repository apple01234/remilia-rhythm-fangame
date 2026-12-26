extends MapScript
## 탑 꼭대기: Master 승급전 b11 탑 관리자. 래더가 막힌 이유와 스칼렛 열쇠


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
	exit_to(at("<"), Vector2i.DOWN, "tower_5", "}")
	person("keeper", at("1"), talk_keeper, Vector2i.DOWN, not GameState.won("b11"))
	chest(at("2"), "tower_top_chest", {"points": 200})
	if GameState.won("b11"):
		place_gate()


func talk_keeper() -> void:
	if GameState.won("b11"):
		await say("keeper", ["{player}, 네가 그 문턱을 넘을 줄은 몰랐다.", "스칼렛 성은 래더 게이트로 가면 된다. 열쇠로 정문을 열어라."])
		return
	if not Cutscene.is_seen("tower_keeper"):
		await Cutscene.play("tower_keeper")
	else:
		await say("keeper", [
			"이 문 너머엔 스칼렛 성이 있다. 기믹도 꼼수도 없는 Relta 승부다.",
			"목표 정확도 92%. 네 손끝이 버틸지 여기서 직접 보겠다.",
		])
	if await ask("keeper", "승급전을 시작할까?", ["시작!", "준비하고 올게요"]) != 0:
		return
	if not await battle("b11"):
		return
	set_tier(7)
	await say("keeper", [
		"문은 열렸다. 약속대로 말해 주지.",
		"예전엔 한 판만 끝나도 채팅창이 험해졌다. 진 쪽은 화를 내고 이긴 쪽은 비웃었지.",
		"REMILIA가 제일 좋아하던 말이 뭔지 아나? ‘한 판 더!’였다.",
		"그 말을 하는 사람이 사라지자, 직접 래더 입구를 막아 버렸지.",
		"지고도 다시 올라오는 사람이 있는지 보겠다더군. 바로 너처럼.",
		"이 열쇠로 스칼렛 성 정문을 열어라. 가서 못다 한 승부를 끝내고 와.",
	])
	give_item("scarlet_key")
	await return_after_win("tower_1")
	Dialogue.toast("래더 게이트에 스칼렛 성이 열렸다!")
