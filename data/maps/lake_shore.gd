extends MapScript
## 은빛 호수 기슭 (Silver 지역 1): 호수 관리인에게 낚싯대를 빌린다


func layout() -> Array:
	return [
		"TTTTTTTTTTTTTTTTTTTTTT",
		"T....,.......TTT.....T",
		"T..1......,..........T",
		"T.......~~~~~~~......T",
		"T......~~~~~~~~~.....T",
		"Ts....~~~~~~~~~~~..2.T",
		"Tss...~~~~~~~~~~~...)>",
		"Tsss...~~~~~~~~~.....T",
		"Tsss....~~~~~~~......T",
		"Tss..%..........;....T",
		"Ts...+..,............T",
		"TTTTTTTTTTTTTTTTTTTTTT",
	]


func title() -> String:
	return "은빛 호수 (Silver)"


func bgm() -> String:
	return "lake"


func setup() -> void:
	exit_to(at(">"), Vector2i.RIGHT, "lake_islands", "{")
	place_gate()
	person("ranger", at("1"), talk_ranger, Vector2i.DOWN, not has_item("fishing_rod") and not GameState.won("b06"))
	chest(at("2"), "lake_shore_chest", {"points": 80})
	spawn("sign", Vector2i(6, 4), {"on_interact": lake_fishing})
	spawn("sign", at(";"), {"on_interact": read_sign})


func read_sign() -> void:
	var lines := [
		"은빛 호수",
		"동쪽 섬들을 지나면 낚시꾼의 선착장이 있다.",
	]
	if not has_item("fishing_rod") and not has_item("silver_scale") and not GameState.won("b06"):
		lines.append("※ 먼저 북서쪽 호수 관리인에게 들러 '은빛 낚싯대'를 빌려 가자!")
	await narrate(lines)


func talk_ranger() -> void:
	if GameState.won("b12"):
		await say("ranger", ["{player}, 성까지 다녀왔다면서? 낚싯대는 급하게 돌려줄 것 없어. 오늘은 입질이 좋거든."])
		return
	if GameState.won("b06"):
		await say("ranger", ["낚시꾼을 이겼다고? 그 양반 오늘 밤 잠 못 자겠네."])
		return
	if has_item("fishing_rod"):
		await say("ranger", ["전설의 물고기는 섬 맨 끝 낚시 포인트에 있어.", "살짝 흔들릴 땐 기다리고, 찌가 쑥 들어가면 그때 당겨!"])
		return
	await say("ranger", [
		"선착장에 있는 양반 만나러 왔어? 전설의 은빛 비늘을 보여 줘야 승부를 받아 줄 텐데.",
		"자, 이거 빌려줄게. 섬 맨 끝에서 한 번 던져 봐.",
	])
	give_item("fishing_rod")
	await say("ranger", ["찌가 까딱할 땐 아직이야. 물속으로 쑥 잠기면 그때 당겨.", "다리 철문은 섬마다 있는 레버로 열고."])
	unmark("ranger")


func lake_fishing() -> void:
	await open_screen("res://scenes/minigame/fishing.tscn")
