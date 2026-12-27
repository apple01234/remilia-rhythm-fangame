extends MapScript
## 다이아 동굴 (Diamond 지역 1): 수정 스위치를 칠 때마다 빨강/파랑 블록이 오르내린다


func layout() -> Array:
	return [
		"###D################",
		"#cc(cc#cccccc#ccccc#",
		"#c1ccc#ccc2cc#cc3cc#",
		"#ccccc#cccccc#ccccc#",
		"#ccccc#cccccc#ccccc#",
		"#ccccc&cccccc?cccc)>",
		"#ccccc#cccccc#ccccc#",
		"#c%ccc#cc5ccc#cc6cc#",
		"#c+c4c#cccccc#ccccc#",
		"####################",
	]


func base_tile() -> String:
	return "c"


func title() -> String:
	return "다이아 동굴 (Diamond)"


func bgm() -> String:
	return "cave"


func setup() -> void:
	GameState.set_var("toggle", 0)
	place_gate()
	door(Vector2i(3, 0), "noodle_temple", "@", Vector2i.UP)
	crystal(at("1"))
	crystal(at("2"))
	block(at("&"), "red")
	block(at("?"), "blue")
	chest(at("3"), "cave1_chest", {"option": "fast"})
	chest(at("5"), "cave1_chest_b", {"points": 120})
	sign_post(at("6"), ["수정 스위치를 치면 빨강과 파랑 블록이 서로 바뀐다.", "내려간 블록 위에서는 스위치를 칠 수 없다.", "입구 북쪽 문은 롱노트 성지 '가래떡 신전'으로 이어진다."])
	person("spelunker", at("4"), talk_spelunker, Vector2i.DOWN, not has_item("lamp"))
	trigger(at(">"), func():
		if not has_item("lamp"):
			await narrate(["앞이 너무 어둡다. 불빛이 없으면 더 들어갈 수 없다."])
			field.player.reset_to(at(")"), Vector2i.LEFT)
			return
		await go("cave_2", "{", Vector2i.RIGHT)
	)


func talk_spelunker() -> void:
	if has_item("lamp"):
		if GameState.won("b12"):
			await say("spelunker", ["스칼렛 성 정복자 {player}! 이제 이 수정 동굴도 네 안방 같겠네."])
		else:
			await say("spelunker", ["동굴 안쪽 룰렛 발판과 수정 스위치는 180 BPM Ramma 손전환 연습에 딱이야. 밟는 타이밍을 잘 봐!"])
		if flag("reached_cave_boss"):
			if await ask("spelunker", "이미 마술사의 방까지 다녀왔네! 지름길로 바로 내려갈래?", ["걸어간다", "마술사의 방으로 바로 이동"]) == 1:
				await go("cave_boss", "{", Vector2i.UP)
		return
	await say("spelunker", ["동굴 깊은 곳은 칠흑같이 어두워. 이 수정 랜턴을 가져가.", "블록 길은 수정 스위치를 쳐서 열어야 해. 순서를 잘 생각해 봐."])
	give_item("lamp")
	unmark("spelunker")
