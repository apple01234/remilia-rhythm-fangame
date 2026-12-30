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
			await say("spelunker", ["{player}, 성까지 다녀왔어? 그런데도 내 랜턴 아직 쓰네. 불은 잘 들어와?"])
		else:
			await say("spelunker", ["안쪽 룰렛 발판은 밟는 순간에 숫자가 딱 멎어. 가고 싶은 섬 번호가 뜨면 바로 올라타."])
		if flag("reached_cave_boss"):
			if await ask("spelunker", "마술사의 방까지 가 봤지? 지름길로 내려갈래?", ["걸어간다", "마술사의 방으로 바로 이동"]) == 1:
				await go("cave_boss", "{", Vector2i.UP)
		return
	await say("spelunker", ["안쪽에선 발밑도 안 보여. 이 수정 랜턴 들고 가.", "길이 막히면 수정 스위치를 쳐 봐. 빨간 블록이랑 파란 블록이 자리를 바꿔."])
	give_item("lamp")
	unmark("spelunker")
