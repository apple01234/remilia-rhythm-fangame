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
			var c := person("cub", spots[k], cub_home, Vector2i.DOWN)
			if GameState.get_var("cubs_rewarded") < cubs_found():
				c.data["mark"] = "★"
			k += 1
	door(Vector2i(5, 6), "town", "{", Vector2i.DOWN)


func on_enter() -> void:
	if flag("met_lion"):
		return
	await wait(0.4)
	await Cutscene.play("sadol_wake")
	var i := await Dialogue.choose(Cast.name_of("lion"), "다시 올라갈 거지?", ["당연하지", "솔직히 좀 무서워"], Cast.color_of("lion"), "lion", "silence")
	if i == 0:
		await Dialogue.show_lines(Cast.name_of("lion"), ["그럴 줄 알았어. 나도 끼워 줘!"], Cast.color_of("lion"), "lion", "showtime")
	else:
		await Dialogue.show_lines(Cast.name_of("lion"), ["나도 첫판엔 그랬어. 그럼 이번엔 같이 가자."], Cast.color_of("lion"), "lion", "silence")
	await Dialogue.show_lines(Cast.name_of("lion"), [
		"여긴 사돌 마을이야. 연못 오른쪽에 게시판 있거든? 거기 첫판 얘기 좀 써 봐. 방장이 읽어 줄걸.",
		"광장에 빨간 깃펜 보이면 그게 래더 게이트야. 레밀리아가 쓰던 건데, 승급할 때마다 갈 데가 늘어나.",
		"일단 동쪽 길로 가자. 광산 수습생이 거기 있을 거야.",
		"아, 맞다. 우리 애들 아홉 마리가 다 길을 잃었어. 작은 사자 보이면 여기로 좀 보내 줘.",
		"치다 박자가 자꾸 밀리면 마을 조율 단말기에서 플레이테스트 한번 해 봐.",
		"저장하려면 X로 메뉴 열고. 챕터 끝날 때는 알아서 저장되니까 걱정 마.",
	], Cast.color_of("lion"), "lion", "silence")
	set_flag("met_lion")
	await Dialogue.show_lines(Cast.name_of("lion"), ["나 먼저 광장에 가 있을게. 길 모르겠으면 나한테 와!"], Cast.color_of("lion"), "lion", "silence")
	await walk(lion, "ddlld")
	remove(lion)


func cub_home() -> void:
	var found := cubs_found()
	var paid := GameState.get_var("cubs_rewarded")
	if found <= paid:
		if GameState.won("b12"):
			await say("cub", ["{player}, 래더 다시 열렸다며? 우리도 이제 사돌단이야!"])
		elif found == CUBS.size():
			await say("cub", ["하나, 둘… 아홉! 다 왔다! 형, 이제 문 닫아도 돼!"])
		else:
			await say("cub", ["나 이제 안 나갈래. 안 온 애들도 데려와 줄 거지? (%d / %d)" % [found, CUBS.size()]])
		return
	await say("cub", ["우리 집 찾아 줘서 고마워! 이거 봐, 다 같이 모았어."])
	GameState.set_var("cubs_rewarded", found)
	give_points((found - paid) * 60)
	for a in field.actors.get_children():
		if a is Actor and a.data.get("id", "") == "cub":
			a.data["mark"] = false
			a.queue_redraw()
	if found == CUBS.size() and not flag("cubs_all"):
		set_flag("cubs_all")
		await say("cub", ["하나, 둘… 아홉! 다 모였다!", "{player}, 이건 우리 아홉이 주는 거야. 두 손으로 받아!"])
		give_points(300)


func bgm() -> String:
	return "town"
