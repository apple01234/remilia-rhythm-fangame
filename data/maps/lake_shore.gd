extends MapScript
## 은빛 호수 기슭 (Silver 지역 1): 호수 관리인에게 낚싯대를 빌린다


func layout() -> Array:
	return [
		"TTTTTTTTTTTTTTTTTTTTTT",
		"T....,.......TTT.....T",
		"T..1......,.......3..T",
		"T.......~~~~~~~......T",
		"T......~~~~~~~~~.....T",
		"Ts....~~~~~~~~~~~..2.T",
		"Tss...~~~~~~~~~~~...)>",
		"Tsss...~~~~~~~~~.....T",
		"Tsss....~~~~~~~......T",
		"Tss..%..........;....T",
		"Ts...+..,...4........T",
		"TTTTTTTTTTTTTTTTTTTTTT",
	]


func title() -> String:
	return "은빛 호수 (Silver)"


func bgm() -> String:
	return "lake"


func setup() -> void:
	person("conductor", at("3"), talk_conductor, Vector2i.DOWN, not Errands.done("frogs"))
	clue_npc("frog", at("4"), "frogs", "frog_shore", ["개굴! 나는 '솔'을 맡았어. 합창에서 세 번째로 불러!"], ["개굴? 합창 연습 중이야. 지휘자님한테 먼저 가 봐."])
	exit_to(at(">"), Vector2i.RIGHT, "lake_islands", "{")
	place_gate()
	person("ranger", at("1"), talk_ranger, Vector2i.DOWN, not has_item("fishing_rod") and not GameState.won("b06"))
	chest(at("2"), "lake_shore_chest", {"points": 80})
	sign_post(at(";"), ["은빛 호수", "동쪽 섬들을 지나면 낚시꾼의 선착장이 있다."])


func talk_ranger() -> void:
	if GameState.won("b06"):
		await say("ranger", ["낚시꾼을 이겼다고? 그 양반 오늘 밤 잠 못 자겠네."])
		return
	if has_item("fishing_rod"):
		await say("ranger", ["전설의 물고기는 섬 맨 끝 낚시 포인트에 있어.", "살짝 흔들릴 땐 기다리고, 찌가 쑥 들어가면 그때 당겨!"])
		return
	await say("ranger", [
		"선착장의 낚시꾼에게 도전하려고? 그 양반은 전설의 은빛 비늘을 보여 주는 사람하고만 붙어.",
		"이 낚싯대를 빌려줄게. 섬 맨 끝 낚시 포인트에서 던져 봐.",
	])
	give_item("fishing_rod")
	await say("ranger", ["요령은 하나. 살짝 흔들릴 땐 기다리고, 찌가 쑥 들어가면 그때 당겨!", "섬 사이 다리 철문은 섬마다 있는 레버로 열 수 있어."])
	unmark("ranger")


## 의뢰: 개구리 합창단 (호수 맵 네 곳의 개구리에게 음과 순서를 듣는다)
const CHOIR := ["미", "도", "솔", "레"]


func talk_conductor() -> void:
	if Errands.done("frogs"):
		await say("conductor", ["미, 도, 솔, 레~ 개굴개굴. 저녁마다 공연하니 들으러 오세요."])
		return
	if not Errands.started("frogs"):
		await say("conductor", [
			"호수 개구리 합창단 지휘자예요. 공연이 코앞인데 큰일이 났어요.",
			"악보가 물에 젖어서 노래 순서를 모르겠대요. 개구리들은 자기 음이랑 순서만 기억하고요.",
			"호숫가, 섬, 갈대 늪, 선착장에 한 마리씩 있어요. 다 듣고 와서 순서를 알려 주세요!",
		])
		await start_errand("frogs")
	var heard := 0
	for f in ["frog_shore", "frog_islands", "frog_reeds", "frog_dock"]:
		heard += 1 if flag(f) else 0
	if heard < 4:
		await say("conductor", ["%d마리 이야기를 들었군요. 네 마리 다 들어야 해요." % heard])
		return
	var names := ["첫", "두", "세", "네"]
	for i in 4:
		var pick: int = await ask("conductor", "%s 번째 음은?" % names[i], ["도", "레", "미", "솔"])
		if pick != ["도", "레", "미", "솔"].find(CHOIR[i]):
			await say("conductor", ["어라, 그 순서면 화음이 엉켜요. 개구리들한테 다시 물어봐 주세요."])
			return
	unmark("conductor")
	await say("conductor", ["미, 도, 솔, 레! 맞아요, 이 소리예요!", "공연 수익에서 조금 드릴게요. 정말 고마워요."])
	await finish_errand("frogs", 150)
