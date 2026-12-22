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


func talk_dj() -> void:
	if GameState.won("b09"):
		await say("icedj", ["다이아 동굴은 래더 게이트로. 거기 마술사는 운까지 실력이라고 우기는 녀석이지."])
		return
	await say("icedj", [
		"손 굳기 전에 리듬 타. 174 BPM, 쉴 틈 없을 거야.",
		"Platinum 승급전, Cold Brew 간다!",
	])
	if await ask("icedj", "승급전을 시작할까?", ["시작!", "준비하고 올게요"]) != 0:
		return
	if not await battle("b09"):
		return
	set_tier(5)
	await say("icedj", [
		"끝까지 안 식네. 손끝에서 열이 다 난다.",
		"REMILIA가 기다리는 게 너 같은 사람일지도 몰라.",
		"다이아 동굴로 가는 게이트를 열어 둘게.",
	])
	unmark("icedj")
