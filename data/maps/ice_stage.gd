extends MapScript
## 빙결 무대: Platinum 승급전 b09 빙결 DJ


func layout() -> Array:
	return [
		"^^^^^^^^^^^^^^",
		"^SSSSSSSSSSSS^",
		"^SttttttttttS^",
		"^Stttt1tttttS^",
		"^SttttttttttS^",
		"^Stt2tttttttS^",
		"^SttttttttttS^",
		"^SSSSSS{SSSSS^",
		"^^^^^^^<^^^^^^",
	]


func base_tile() -> String:
	return "t"


func title() -> String:
	return "빙결 무대"


func bgm() -> String:
	return "snow"


func setup() -> void:
	exit_to(at("<"), Vector2i.DOWN, "snow_cave", "}")
	person("icedj", at("1"), talk_dj, Vector2i.DOWN, not GameState.won("b09"))
	chest(at("2"), "ice_stage_chest", {"points": 120})
	if GameState.won("b09"):
		place_boss_gate()


func talk_dj() -> void:
	if GameState.won("b12"):
		await say("icedj", [
			"{player}, 레밀리아한테 여기 냉각수 좀 찾아가라고 해 줘.",
			"방송 켤 때마다 새로 타더라. 여기 벌써 세 잔이야.",
		])
		return
	if GameState.won("b09"):
		await say("icedj", [
			"아직도 손끝에 열기 안 식었네, {player}.",
			"다이아 동굴 입구 북쪽에 '가래떡 신전'도 열렸어. 롱노트 땡기면 거기도 들러 봐!",
		])
		return
	if not Cutscene.is_seen("ice_drop"):
		await Cutscene.play("ice_drop")
	else:
		await say("icedj", [
			"손 굳기 전에 리듬 타. 174 BPM, 여기부턴 기믹 없이 순수 실력 승부야.",
			"Reta 승급전, Cold Brew! 목표 정확도 88% 넘겨 봐.",
		])
	if await ask("icedj", "바로 붙어 볼까?", ["시작!", "좀 있다가"]) != 0:
		return
	if not await battle("b09"):
		return
	set_tier(5)
	await say("icedj", [
		"…컵 좀 받아 줄래? 방송 게시판에 분실물로 올려 줘. 방장이 보면 찾아가겠지.",
		"다이아 동굴이랑 가래떡 신전 게이트 열어 뒀어. 편할 때 가 봐.",
	])
	open_boss_gate("래더 게이트에 다이아 동굴과 가래떡 신전이 열렸다!")
	unmark("icedj")
