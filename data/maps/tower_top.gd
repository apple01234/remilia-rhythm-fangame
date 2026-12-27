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
			"스칼렛 성의 문이 다시 열렸군, {player}. 내 눈앞에서 두 번이나 예상을 깨뜨렸어.",
			"이제 탑 위에서 내려다보는 래더에 험한 말 대신 웃음소리가 올라온다. 정말 고맙다, 그랜드 마스터.",
		])
		return
	if GameState.won("b11"):
		await say("keeper", ["{player}, 네가 그 문턱을 넘을 줄은 몰랐다.", "스칼렛 성은 래더 게이트로 가면 된다. 열쇠로 정문을 열어라."])
		return
	if not Cutscene.is_seen("tower_keeper"):
		await Cutscene.play("tower_keeper")
	else:
		await say("keeper", [
			"이 문 너머엔 스칼렛 성이 있다. 기믹도 꼼수도 없는 190 BPM Relta 승부다.",
			"목표 정확도 92%. 네 손끝이 버틸지 여기서 직접 보겠다.",
		])
	if await ask("keeper", "승급전을 시작할까?", ["시작!", "준비하고 올게요"]) != 0:
		return
	if not await battle("b11"):
		return
	set_tier(7)
	await say("keeper", [
		"문은 열렸다. 약속대로 내가 지켜본 것만 말해 주지.",
		"한때 이 래더는 매일 밤 채팅창이 험해졌다. 진 쪽은 남 탓을 하며 화를 냈고, 이긴 쪽은 상대를 비웃었지.",
		"어느 날, 그 광경을 말없이 내려다보던 REMILIA가 직접 정문을 걸어 잠갔다.",
		"그 사람이 무슨 마음으로 문을 닫았는진 바깥사람인 나도 끝내 듣지 못했어. ...다만, 네 품의 그 낡은 블랙박스를 보면 어쩌면 직접 답을 들을 수 있을지도 모르겠군.",
		"이 열쇠로 스칼렛 성 정문을 열어라. 가서 직접 확인하고 와.",
	])
	give_item("scarlet_key")
	unmark("keeper")
	open_boss_gate("래더 게이트에 스칼렛 성이 열렸다!")
