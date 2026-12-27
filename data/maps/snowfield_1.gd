extends MapScript
## 백금 설원 (Platinum 지역 1): 코코아를 받아야 북쪽 길을 지나갈 수 있다


func layout() -> Array:
	return [
		"^^^^^^^^^^^^^^^^>^^^",
		"^SSSSSSSSSSSSSSS}SS^",
		"^SSIIIIIIIISSSS^S^^^",
		"^SSIIIII^IISSSS^2^^^",
		"^SSIIIIIIII!SSS^S^^^",
		"^SSSSSSSSSSSSSSSSSS^",
		"^SS1SSSSSSSSSSSSSSS^",
		"^SRRRRSSSSSSSS;SSSS^",
		"^SWWWWSSSSSSSSSSSSS^",
		"^SSS%SSSSSSSSSSSSSS^",
		"^SSS+SSSSSSSSSSSSSS^",
		"^^^^^^^^^^^^^^^^^^^^",
	]


func base_tile() -> String:
	return "S"


func title() -> String:
	return "백금 설원 (Platinum)"


func bgm() -> String:
	return "snow"


func setup() -> void:
	exit_to(at(">"), Vector2i.UP, "snowfield_2", "{")
	place_gate()
	person("snow", at("1"), talk_cocoa, Vector2i.DOWN, not has_item("hot_cocoa") and not flag("snow_pass"))
	if not flag("snow_pass"):
		person("snow", at("2"), talk_guard, Vector2i.DOWN)
	chest(at("!"), "snow1_chest", {"points": 100})
	sign_post(at(";"), ["백금 설원", "\"차가운 머리, 뜨거운 손\"", "얼음 위에서 멈출 곳을 미리 읽듯, Reta 174 BPM 고속 스트림도 눈을 먼저 보내야 버틴다."])
	person("merchant", Vector2i(11, 7), func():
		await say("merchant", ["설원 방한복이랑 아이스 노트 스킨 있어! 추운 곳에서 칠 땐 역시 시원한 배색이지."])
		await open_skin_shop("snow")
	, Vector2i.DOWN)


func talk_cocoa() -> void:
	if GameState.won("b12"):
		await say("snow", ["{player}! 스칼렛 성까지 뚫고 돌아온 거야? 축하 코코아 한 잔 더 타 줄게!"])
		return
	if GameState.won("b09"):
		await say("snow", ["{player}! 빙결 DJ를 꺾고도 멀쩡하네? 이 설원이 갑자기 따뜻한 것 같아."])
		return
	if has_item("hot_cocoa") or flag("snow_pass"):
		await say("snow", ["몸 녹였어? 빙결 DJ 무대는 북쪽 얼음 들판 너머야. Reta부턴 기믹 없는 순수 실력 승부래!"])
		return
	await say("snow", ["어이쿠, 그 차림으로 설원에 왔어? 얼어붙겠다!", "자, 따뜻한 코코아. 이거 마시면 좀 버틸 거야."])
	give_item("hot_cocoa")
	unmark("snow")


func talk_guard() -> void:
	if not has_item("hot_cocoa"):
		await say("snow", ["여기서부턴 진짜 추워. 몸을 녹일 게 없으면 못 보내 줘.", "아래 오두막 앞 사람한테 코코아를 얻어 와."])
		return
	await say("snow", ["코코아 냄새! 그거면 버틸 수 있겠다. 조심해서 가!"])
	set_flag("snow_pass")
	for a in field.actors_at(at("2")):
		await walk(a, "uu")
		remove(a)
