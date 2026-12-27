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
		await say("trainee", ["{player}님! 스칼렛 성까지 정복하시고 광산까지 놀러 와 주셨어요?", "저도 이제 반장님한테 인정받아서 STEP 2 연습 중이에요!"])
	elif GameState.won("b08"):
		await say("trainee", ["트기장 우승 진짜 축하드려요, {player}님! 광산 게시판에 우승 기사 붙여 놨어요!"])
	elif GameState.won("b03"):
		await say("trainee", ["반장님까지 꺾었다면서요? 광산 애들 다 {player}님 얘기만 해요!"])
	else:
		await say("trainee", ["반장님은 광산 맨 안쪽에 계셔요. 묵직한 동시치기랑 '채굴 압력' 조심하세요!", "바위가 구석에 박히면 표지판에서 바로 제자리로 되돌릴 수 있어요!"])


func talk_miner() -> void:
	if flag("lunch_done"):
		if GameState.won("b12"):
			await say("miner", ["래더도 다시 열리고 배도 든든하고! {player}, 최고다!"])
		else:
			await say("miner", ["도시락 덕분에 힘이 난다! 오늘도 캐러 간다!"])
	elif has_item("lunchbox"):
		take_item("lunchbox")
		set_flag("lunch_done")
		await say("miner", ["오오, 내 도시락! 고맙다, 신입!", "이건 답례야. 룰렛 한 번 돌릴 만큼은 될 거다."])
		give_points(100)
		unmark("miner")
	else:
		await say("miner", ["아이고, 광산 1층에 도시락을 두고 왔는데 바위 때문에 못 들어가겠어.", "혹시 찾으면 갖다 줄래?"])
