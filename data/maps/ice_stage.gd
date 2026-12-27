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
			"Yo, 그랜드 마스터 {player}! 스칼렛 성까지 뚫고 나니까 설원 플로어가 아예 핫해졌어!",
			"래더 다시 열렸으니 기념으로 200 BPM 리믹스 세트 하나 준비해 뒀지. 언제든 놀러 와!",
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
		"끝까지 안 식네. 솔직히 좀 놀랐다.",
		"다이아 동굴이랑 가래떡 신전 게이트 열어 뒀어. 편할 때 가 봐.",
	])
	open_boss_gate("래더 게이트에 다이아 동굴과 가래떡 신전이 열렸다!")
	unmark("icedj")
