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
		await say("merchant", ["손부터 녹이세요. 방한복 보러 오셨죠? 여기 아이스 노트도 있습니다."])
		await open_skin_shop("snow")
	, Vector2i.DOWN)


func talk_cocoa() -> void:
	if GameState.won("b12"):
		await say("snow", ["{player}, 성까지 다녀왔다며? 오늘은 코코아에 초콜릿도 한 조각 넣어 줄게."])
		return
	if GameState.won("b09"):
		await say("snow", ["빙결 DJ랑 한 판 치고 왔어? 장갑 좀 벗어 봐. 손에서 김이 다 나네!"])
		return
	if has_item("hot_cocoa") or flag("snow_pass"):
		await say("snow", ["이제 손가락 좀 움직여져? 북쪽 얼음 들판을 지나면 빙결 DJ 무대야. Reta부터는 기믹이 없대."])
		return
	await say("snow", ["아이고, 손이 새파랗네. 이거 받아.", "코코아 다 마실 때까진 두 손으로 꼭 쥐고 있어."])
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
