extends MapScript
## 사돌이네 집. 프롤로그 뒤 여기서 깨어나 사돌이를 만난다. 그 뒤 사돌이는 마을 광장에 있다.

var lion: Actor


func layout() -> Array:
	return [
		"wwwwwwwwwww",
		"wnFFFFFFFnw",
		"wF@FFFF1FFw",
		"wFFFFFFFFFw",
		"wFFnnFFFF2w",
		"wFFFF>FFFFw",
		"wwwwwDwwwww",
	]


func base_tile() -> String:
	return "F"


func title() -> String:
	return "사돌이네 집"


func setup() -> void:
	if not flag("met_lion"):
		lion = person("lion", at("1"), func(): pass, Vector2i.LEFT)
	sign_post(at("2"), ["벽에 사돌단 깃발이 걸려 있다.", "\"즐겁게 치고, 끝까지 올라간다\"", "그 아래에 쪽지가 붙어 있다: \"아기 사자들이 래더 여기저기서 길을 잃었어요. 보면 집으로 보내 주세요! (%d / %d)\"" % [cubs_found(), CUBS.size()]])
	# 집으로 돌아온 아기 사자들
	var spots := [Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1), Vector2i(5, 1), Vector2i(6, 1), Vector2i(7, 1), Vector2i(8, 1), Vector2i(1, 3), Vector2i(9, 3)]
	var k := 0
	for id in CUBS:
		if flag("cub_" + id):
			person("cub", spots[k], cub_home, Vector2i.DOWN, GameState.get_var("cubs_rewarded") < cubs_found())
			k += 1
	door(Vector2i(5, 6), "town", "{", Vector2i.DOWN)


func on_enter() -> void:
	if flag("met_lion"):
		return
	await wait(0.4)
	await narrate(["...", "따뜻한 이불 냄새가 난다."])
	await Dialogue.show_lines(Cast.name_of("lion"), [
		"이제 좀 정신 들어? 래더 입구에 쓰러져 있길래 업고 왔어.",
		"난 사돌이야. 다들 모여서 래더 돌리는 맛에 사는데, 요즘은 영 조용하네.",
		"첫판 상대가 REMILIA였지? 여기선 그걸 ‘교통사고’라고 해.",
		"요새 누가 올라가든 그렇게 돌려보내거든. 왜 그러는지는 아무도 몰라.",
	], Cast.color_of("lion"), "lion", "silence")
	var i := await Dialogue.choose(Cast.name_of("lion"), "다시 올라가 볼 거지?", ["당연하지", "...조금 무서운데"], Cast.color_of("lion"), "lion", "silence")
	if i == 0:
		await Dialogue.show_lines(Cast.name_of("lion"), ["좋아! 그럼 나도 같이 갈래."], Cast.color_of("lion"), "lion", "showtime")
	else:
		await Dialogue.show_lines(Cast.name_of("lion"), ["나도 첫판엔 그랬어. 이번엔 같이 가자."], Cast.color_of("lion"), "lion", "silence")
	await Dialogue.show_lines(Cast.name_of("lion"), [
		"여긴 사돌 마을이야. Beginner는 다 여기서 시작해.",
		"승급전 이기면 래더 게이트로 다음 지역이 열려.",
		"일단 동쪽 길 막고 있는 광산 수습생한테 가 보자.",
		"박자가 밀린다 싶으면 마을 조율 단말기에서 플레이테스트 돌려 봐.",
		"저장은 X 눌러서 메뉴 열면 되고, 챕터 깰 때마다 자동저장도 돼.",
	], Cast.color_of("lion"), "lion", "silence")
	set_flag("met_lion")
	await Dialogue.show_lines(Cast.name_of("lion"), ["난 광장에 먼저 가 있을게. 막히면 언제든 말 걸어!"], Cast.color_of("lion"), "lion", "silence")
	await walk(lion, "ddlld")
	remove(lion)


func cub_home() -> void:
	var found := cubs_found()
	var paid := GameState.get_var("cubs_rewarded")
	if found <= paid:
		await say("cub", ["집이 최고야! 사돌단 만세!"])
		return
	await say("cub", ["데려다줘서 고마워! 이거, 우리가 모은 거야."])
	GameState.set_var("cubs_rewarded", found)
	give_points((found - paid) * 60)
	for a in field.actors.get_children():
		if a is Actor and a.data.get("id", "") == "cub":
			a.data["mark"] = false
			a.queue_redraw()
	if found == CUBS.size() and not flag("cubs_all"):
		set_flag("cubs_all")
		await say("cub", ["우리 아홉 마리 다 모였다! 이제 우리도 사돌단이야!", "{player}한테 주는 특별 선물!"])
		give_points(300)


func bgm() -> String:
	return "town"
