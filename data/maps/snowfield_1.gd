extends MapScript
## 백금 설원 (Platinum 지역 1): 코코아를 받아야 북쪽 길을 지나갈 수 있다


func layout() -> Array:
	return [
		"^^^^^^^^^^^^^^^^>^^^",
		"^4SSSSSSSSSSSSSS}SS^",
		"^SSIIIIIIIISSSS^S^^^",
		"^SSIIIII^IISSSS^2^^^",
		"^SSIIIIIIII!SSS^S^^^",
		"^SSSSSSSSSSSSSSSSSS^",
		"^SS1SSSSSSSSSSSSSSS^",
		"^SRRRRSSSSSSSS;SSSS^",
		"^SWWWWSSSSSSSSSSSSS^",
		"^SSS%SSSSSSSSSSSS3S^",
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
	person("snow_kid", at("3"), talk_snow_kid, Vector2i.DOWN, not Errands.done("snowman"))
	clue_npc("snowman", at("4"), "snowman", "snowman_a", ["눈사람 모자 속에 쪽지가 있다.", "\"찾았다! 하나\""], ["눈사람이다. 코가 당근이 아니라 솔방울이다."])
	exit_to(at(">"), Vector2i.UP, "snowfield_2", "{")
	place_gate()
	person("snow", at("1"), talk_cocoa, Vector2i.DOWN, not has_item("hot_cocoa") and not flag("snow_pass"))
	if not flag("snow_pass"):
		person("snow", at("2"), talk_guard, Vector2i.DOWN)
	chest(at("!"), "snow1_chest", {"points": 100})
	sign_post(at(";"), ["백금 설원", "\"차가운 머리, 뜨거운 손\"", "얼음 위에서는 막힐 때까지 미끄러진다."])


func talk_cocoa() -> void:
	if has_item("hot_cocoa") or flag("snow_pass"):
		await say("snow", ["몸 녹였어? 빙결 DJ 무대는 북쪽 얼음 들판 너머야."])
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


## 의뢰: 눈사람 찾기 (설원 1, 2, 얼음 동굴에 하나씩)
func talk_snow_kid() -> void:
	if Errands.done("snowman"):
		await say("snow_kid", ["다음엔 숨바꼭질 하자! 이번엔 내가 숨을게!"])
		return
	if not Errands.started("snowman"):
		await say("snow_kid", [
			"{player}! 눈사람 숨바꼭질 하자!",
			"내가 눈사람 세 개를 만들어서 숨겨 놨어. 이 설원 어딘가, 위쪽 얼음판 너머, 그리고 얼음 동굴!",
			"찾으면 모자 속 쪽지를 읽어 봐. 셋 다 찾으면 상 줄게!",
		])
		await start_errand("snowman")
	var found := 0
	for f in ["snowman_a", "snowman_b", "snowman_c"]:
		found += 1 if flag(f) else 0
	if found < 3:
		await say("snow_kid", ["%d개 찾았어? 아직 남았어! 헤헤." % found])
		return
	unmark("snow_kid")
	await say("snow_kid", ["우와, 다 찾았어?! 반칙 아니지?", "자, 내 용돈! 아껴 쓰라고 엄마가 그랬어."])
	await finish_errand("snowman", 150)
