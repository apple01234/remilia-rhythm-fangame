extends MapScript
## 탑 꼭대기: Master 승급전 b11 탑 관리자. 래더가 막힌 이유와 스칼렛 열쇠


func layout() -> Array:
	return [
		"wwwwwwwwwwwwww",
		"wttttttttttttw",
		"wtPttt1ttttPtw",
		"wttttttttttttw",
		"wtt2tttttttttw",
		"wtPttttttttPtw",
		"wtttttt{tttttw",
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
		place_boss_gate()


func on_enter() -> void:
	set_flag("reached_tower_top")


func talk_keeper() -> void:
	if GameState.won("b12"):
		await say("keeper", [
			"{player}, 그날 비워 둔 칸을 마저 채웠네. 한번 보겠나?",
			"‘래더 재개.’ 이 네 글자를 적는 데 이렇게 오래 걸릴 줄이야.",
		])
		return
	if GameState.won("b11"):
		await say("keeper", ["{player}, 열쇠는 잘 챙겼나?", "래더 게이트에서 스칼렛 성으로 가게. 그 열쇠로 정문을 열 수 있네."])
		return
	if not Cutscene.is_seen("tower_keeper"):
		await Cutscene.play("tower_keeper")
	else:
		await say("keeper", [
			"다시 왔군. Relta 승급전은 190 BPM일세. 따로 걸어 둔 장치는 없네.",
			"정확도 92%. 여기서 기다릴 테니 준비되면 말하게.",
		])
	if await ask("keeper", "명부에 다음 줄을 적어 볼까?", ["시작!", "준비하고 올게요"]) != 0:
		return
	if not await battle("b11"):
		return
	set_tier(7)
	await say("keeper", [
		"문을 열었네. 이제 그날 내가 본 걸 말해 주지.",
		"마지막 날, 채팅창에 진 사람들 이름이 줄줄이 올라왔네.",
		"레밀리아가 하나씩 지우다 말고 내려오더군. 내게서 열쇠를 받아 가더니 문을 잠갔지.",
		"이튿날 열쇠를 돌려주면서 딱 한 명만 들여보내 달라고 했네.",
		"{player}. 자네 이름이었어. 자, 이걸로 스칼렛 성 정문을 열게.",
	])
	give_item("scarlet_key")
	unmark("keeper")
	open_boss_gate("래더 게이트에 스칼렛 성이 열렸다!")
