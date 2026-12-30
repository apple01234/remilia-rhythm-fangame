extends MapScript
## 고철 광산 입구 (Iron 지역 1)


func layout() -> Array:
	return [
		"#########D############",
		"#.......#}#........!.#",
		"#..,....#r#..........#",
		"#.......#r#....,.....#",
		"#.......=r=...1......#",
		"#..2....=r=..........#",
		"]<=======r===========#",
		"#.......=r=..........#",
		"#..%....=r=....3.....#",
		"#..+....===......,...#",
		"#..........;.........#",
		"######################",
	]


func title() -> String:
	return "고철 광산 입구 (Iron)"


func bgm() -> String:
	return "mine"


func setup() -> void:
	exit_to(at("]"), Vector2i.LEFT, "town", "9")
	door(Vector2i(9, 0), "mine_1", "{", Vector2i.UP)
	place_gate()
	var miner := person("miner", at("1"), talk_miner, Vector2i.DOWN)
	if not flag("lunch_done"):
		miner.data["mark"] = "★"
	person("trainee", at("2"), talk_trainee_mine, Vector2i.DOWN)
	sign_post(at("3"), ["고철 광산", "\"녹슨 손가락도 치다 보면 빛난다\"", "묵직한 동시치기(점프스트림)로 광산 반장의 '채굴 압력'을 버텨 내라."])
	sign_post(at(";"), ["래더 게이트: 열린 지역으로 바로 갈 수 있다."])
	chest(at("!"), "mine_entrance_chest", {"points": 60})


func talk_trainee_mine() -> void:
	if GameState.won("b12"):
		await say("trainee", ["{player} 님, 저도 이제 STEP 2 쳐요.", "반장님이 오늘 처음으로 고개를 끄덕여 주셨어요!"])
	elif GameState.won("b08"):
		await say("trainee", ["{player} 님, 우승 축하드려요! 제가 광산 게시판에 기사 붙여 놨어요. 출근하면 다들 보라고요."])
	elif GameState.won("b03"):
		await say("trainee", ["{player} 님, 반장님한테 이기셨다면서요? 다들 저한테 어떻게 치셨냐고 물어봐요."])
	else:
		await say("trainee", ["반장님은 제일 안쪽에 계세요. ‘채굴 압력’ 때 동시치기 조심하시고요.", "바위가 구석에 끼면 표지판에서 되돌리시면 돼요."])


func talk_miner() -> void:
	if flag("lunch_done"):
		if GameState.won("b12"):
			await say("miner", ["{player}, 덕분에 오늘은 퇴근하고 동생이랑 래더 한 판 하기로 했어."])
		else:
			await say("miner", ["도시락 먹고 나니 이제야 곡괭이 들 힘이 나네."])
	elif has_item("lunchbox"):
		take_item("lunchbox")
		set_flag("lunch_done")
		await say("miner", ["아이고, 내 도시락! 고맙다, 신입.", "자, 이걸로 룰렛 한 번 돌려."])
		give_points(100)
		unmark("miner")
	else:
		await say("miner", ["1층에 도시락을 놓고 왔어. 다시 가 보니 바위가 떡하니 길을 막고 있더라고.", "혹시 보거든 좀 갖다줄래?"])
