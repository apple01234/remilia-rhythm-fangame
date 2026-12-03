extends MapScript
## 고철 광산 입구 (Iron 지역 1)


func layout() -> Array:
	return [
		"#########D############",
		"#.......#}#........!.#",
		"#..,....#r#..........#",
		"#.......#r#....,.....#",
		"#.......=r=...1...4..#",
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
	person("old_miner", at("4"), talk_old_miner, Vector2i.DOWN, not Errands.done("ore"))
	exit_to(at("]"), Vector2i.LEFT, "town", "9")
	door(Vector2i(9, 0), "mine_1", "{", Vector2i.UP)
	place_gate()
	person("miner", at("1"), talk_miner, Vector2i.DOWN, not flag("lunch_done"))
	talker("trainee", at("2"), ["반장님은 광산 맨 안쪽에 계셔.", "광산 안에는 바위 퍼즐이 있어. 바위가 구석에 박히면 밖에 나갔다 오면 제자리로 돌아가!"])
	sign_post(at("3"), ["고철 광산", "\"녹슨 손가락도 치다 보면 빛난다\""])
	sign_post(at(";"), ["래더 게이트: 열린 지역으로 바로 갈 수 있다."])
	chest(at("!"), "mine_entrance_chest", {"points": 60})


func talk_miner() -> void:
	if flag("lunch_done"):
		await say("miner", ["도시락 덕분에 힘이 난다! 오늘도 캐러 간다!"])
	elif has_item("lunchbox"):
		take_item("lunchbox")
		set_flag("lunch_done")
		await say("miner", ["오오, 내 도시락! 고맙다, 신입!", "이건 답례야. 룰렛 한 번 돌릴 만큼은 될 거다."])
		give_points(100)
		unmark("miner")
	else:
		await say("miner", ["아이고, 광산 1층에 도시락을 두고 왔는데 바위 때문에 못 들어가겠어.", "혹시 찾으면 갖다 줄래?"])


## 의뢰: 광맥 조각 세 개 (광산 1~3층에 하나씩)
func talk_old_miner() -> void:
	if Errands.done("ore"):
		await say("old_miner", ["그 광맥 조각으로 메트로놈 추를 만들었지. 땡, 땡, 땡. 박자가 아주 정직해."])
		return
	if not Errands.started("ore"):
		await say("old_miner", [
			"젊은이, 귀가 좋아 보이는군. 늙은이 부탁 하나 들어 주겠나?",
			"이 광산 광맥은 두드리면 맑은 소리가 나. 그걸로 메트로놈 추를 만들거든.",
			"요즘 무릎이 시원찮아서 안쪽까지 못 들어가. 반짝이는 광맥 조각 세 개만 모아 주게.",
			"1층 구석, 2층 안쪽 방, 3층 갱도 서쪽. 반짝이는 게 보이면 밟으면 된다네.",
		])
		await start_errand("ore")
	var n: int = GameState.items.get("ore", 0)
	if n < 3:
		await say("old_miner", ["지금 %d개로군. 1층 구석, 2층 안쪽 방, 3층 갱도 서쪽이야." % n])
		return
	take_item("ore", 3)
	unmark("old_miner")
	await say("old_miner", ["오오, 이 소리! 똑같이 세 번 두드려도 셋 다 음이 조금씩 달라.", "리듬게임도 그렇지? 같은 노트라도 칠 때마다 다르니까. 고맙네."])
	await finish_errand("ore", 150)
