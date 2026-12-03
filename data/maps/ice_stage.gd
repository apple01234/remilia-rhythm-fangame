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
	exit_to(at("<"), Vector2i.DOWN, "snowfield_2", Vector2i(13, 1))
	person("icedj", at("1"), talk_dj, Vector2i.DOWN, not GameState.won("b09"))
	chest(at("2"), "ice_stage_chest", {"points": 120})


func talk_dj() -> void:
	if GameState.won("b09"):
		await say("icedj", ["다이아 동굴은 래더 게이트로. 거기 마술사는 운까지 실력이라고 우기는 녀석이지."])
		return
	await say("icedj", [
		"설원 끝까지 왔네. 춥지? 리듬게임은 머리가 차가워야 해. 냉각수 같은 거지.",
		"열 받는 순간 손이 굳어. 그러면 끝이야.",
		"Platinum 승급전. 콜드 브루 한 잔 하고 가!",
	])
	if await ask("icedj", "승급전을 시작할까?", ["시작!", "준비하고 올게요"]) != 0:
		return
	if not await battle("b09"):
		return
	set_tier(5)
	await say("icedj", [
		"...녹았다. 내 무대가.",
		"너 끝까지 안 흔들리더라. 진 판에서도 웃는 얼굴이었고.",
		"REMILIA가 찾는 게 그런 사람일지도 몰라.",
		"다이아 동굴로 가는 래더 게이트를 열어 둘게.",
	])
	unmark("icedj")
