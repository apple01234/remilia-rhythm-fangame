extends MapScript
## 다이아 동굴 (Diamond 지역 1): 수정 스위치를 칠 때마다 빨강/파랑 블록이 오르내린다


func layout() -> Array:
	return [
		"####################",
		"#ccccc#cccccc#ccccc#",
		"#c1ccc#ccc2cc#cc3cc#",
		"#ccccc#cccccc#ccccc#",
		"#ccccc#cccccc#ccccc#",
		"#ccccc&cccccc?cccc)>",
		"#ccccc#cccccc#ccccc#",
		"#c%ccc#cc5ccc#cc6cc#",
		"#c+c4c#cccccc#ccc7c#",
		"####################",
	]


func base_tile() -> String:
	return "c"


func title() -> String:
	return "다이아 동굴 (Diamond)"


func bgm() -> String:
	return "cave"


func setup() -> void:
	spawn("sign", at("7"), {"on_interact": talk_echo})
	GameState.set_var("toggle", 0)
	place_gate()
	crystal(at("1"))
	crystal(at("2"))
	block(at("&"), "red")
	block(at("?"), "blue")
	chest(at("3"), "cave1_chest", {"option": "fast"})
	chest(at("5"), "cave1_chest_b", {"points": 120})
	sign_post(at("6"), ["수정 스위치를 치면 빨강과 파랑 블록이 서로 바뀐다.", "내려간 블록 위에서는 스위치를 칠 수 없다."])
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
		await say("spelunker", ["동굴 안쪽 룰렛 발판은 숫자가 계속 바뀌어. 밟는 순간의 숫자로 날아가니까 잘 봐!"])
		return
	await say("spelunker", ["동굴 깊은 곳은 칠흑같이 어두워. 이 수정 랜턴을 가져가.", "블록 길은 수정 스위치를 쳐서 열어야 해. 순서를 잘 생각해 봐."])
	give_item("lamp")
	unmark("spelunker")


## 의뢰: 동굴의 메아리 (들려준 여섯 소리를 기억해서 따라 한다)
const ECHO := ["D", "F", "F", "K", "J", "D"]


func talk_echo() -> void:
	if Errands.done("echo"):
		await narrate(["메아리 바위가 조용히 빛난다. 가끔 D F F K J D가 들려온다."])
		return
	if not Errands.started("echo"):
		await narrate([
			"벽에 귀처럼 생긴 바위가 붙어 있다. 바위에 글씨가 새겨져 있다.",
			"\"메아리를 따라 부르는 자에게 수정을 나눠 주리라\"",
		])
		await start_errand("echo")
	await narrate(["바위에 귀를 대자 소리가 울린다. 한 번만 들려준다."] + ECHO.map(func(k): return "...%s..." % k))
	for i in ECHO.size():
		var pick: int = await ask("system", "%d번째 소리는?" % (i + 1), ["D", "F", "J", "K"])
		if pick != ["D", "F", "J", "K"].find(ECHO[i]):
			await narrate(["메아리가 흩어졌다. 처음부터 다시 들어 보자."])
			return
	await narrate(["바위가 같은 소리로 대답한다. 바위 틈에서 수정 조각이 굴러 나왔다."])
	await finish_errand("echo", 150)
