extends MapScript
## 사돌 마을: 거점. 단말기(자유곡, 싱크 보정, V-ARCHIVE), 미니게임, 룰렛 상점, 트기장, 래더 게이트.
## 전투: b02 광산 수습생(튜토리얼), b05 사돌이


func layout() -> Array:
	return [
		"TTTTTTTTTTTTTTTTTTTTTTTTTTTTTT",
		"T.,....T......,.....T......,!T",
		"T.RRRRR..RRRRR....RRRRRRRR...T",
		"T.RRRRR..RRRRR....RRRRRRRR...T",
		"T.WWDWW..WWDWW....WWWWDWWW...T",
		"T...{......}..........(......T",
		"T...=......=..........=......T",
		"T...=......=..........=......T",
		"T..1=..2...=...3..0...=...,..T",
		"T...=......=..........=...TTTT",
		"T===========================9>",
		"T........=.............=...TTT",
		"T.4..5...=......%......=.....T",
		"T........=......+......=.....T",
		"T..6.....=....,....7...=..8..T",
		"T.~~~~...=.............=.....T",
		"T&~~~~...===============.....T",
		"T.~~~~$.............,........T",
		"T,.......;............._.....T",
		"TTTTTTTTTTTTTTTTTTTTTTTTTTTTTT",
	]


func title() -> String:
	return "사돌 마을 (Beginner)"


func bgm() -> String:
	return "town"


func setup() -> void:
	door(Vector2i(4, 4), "lion_house", ">", Vector2i.UP)
	door(Vector2i(11, 4), "roulette_shop", "@", Vector2i.UP)
	door(Vector2i(22, 4), "arena", "@", Vector2i.UP)
	exit_to(at(">"), Vector2i.RIGHT, "mine_entrance", "<")
	if not GameState.won("b02"):
		person("trainee", at("9"), talk_trainee, Vector2i.LEFT, true)
	person("elder", at("1"), talk_elder)
	talker("kid", at("2"), [
		"트기장은 일요일마다 열려! 골드 티어가 되면 결승에 나갈 수 있대.",
		"나도 크면 REMILIA처럼 4버튼 고수가 될 거야!",
	])
	person("villager", at("3"), talk_villager)
	terminal(at("4"), Color(0.3, 0.9, 1.0), free_play_terminal)
	terminal(at("5"), Color(0.4, 1.0, 0.5), calibration_terminal)
	terminal(at("8"), Color(0.75, 0.45, 1.0), varchive_terminal)
	terminal(Vector2i(26, 12), Color(1.0, 0.72, 0.25), dodge_terminal)
	spawn("sign", Vector2i(6, 15), {"on_interact": town_fishing})
	person("metronome", at("6"), talk_metronome, Vector2i.DOWN)
	person("watcher", at("7"), talk_watcher, Vector2i.DOWN)
	person("luna", Vector2i(13, 12), talk_luna, Vector2i.DOWN, not flag("luna_met"))
	place_gate()
	person("lion", at("_"), talk_lion, Vector2i.DOWN, GameState.won("b04") and not GameState.won("b05"))
	sign_post(at(";"), ["사돌 마을", "북쪽: 사돌이네 집, 룰렛 상점, 트기장   동쪽: 고철 광산", "광장의 래더 게이트로 열린 지역에 바로 갈 수 있다."])
	chest(at("!"), "town_chest", {"points": 50})
	pickup(at("$"), "town_pond", {"points": 30})
	person("postman", at("0"), talk_postman, Vector2i.DOWN, not flag("mail_got") or (mail_done() == MAIL.size() and not flag("mail_reward")))
	cub(at("&"), "town", ["연못에 비친 내 얼굴 보다가 길을 잃었어..."])


func talk_postman() -> void:
	if flag("mail_reward"):
		await say("postman", ["덕분에 편지가 다 제자리를 찾았어. 사돌 마을 우체국은 언제나 열려 있다네!"])
		return
	if not flag("mail_got"):
		await say("postman", [
			"래더가 막힌 뒤로 편지가 이렇게나 쌓였어.",
			"자네, 래더를 올라간다고? 그럼 가는 길에 이 편지 좀 전해 주겠나?",
			"받는 사람은 고철 광산의 광부 동생, 구릿빛 톨게이트 직원, 얼음 동굴 은둔자, 그리고... 스칼렛 성의 서고지기 메이드.",
			"마지막 건 좀 멀지? 하하. 서두를 필요는 없어. 다 전하면 다시 들러 주게.",
		])
		set_flag("mail_got")
		unmark("postman")
		give_item("letters")
		return
	var left := MAIL.size() - mail_done()
	if left > 0:
		await say("postman", ["아직 %d통 남았네. 받는 사람 머리 위에 !가 떠 있을 거야." % left])
		return
	await say("postman", ["전부 전했다고? 스칼렛 성까지! 대단하군.", "이건 우체국에서 주는 감사의 표시야."])
	set_flag("mail_reward")
	unmark("postman")
	take_item("letters")
	give_points(200)


func free_play_terminal() -> void:
	await narrate(["자유곡 단말기. 원하는 곡으로 연습할 수 있다. (기록과 포인트는 없다)", "osz 파일이나 BMS 폴더를 user://songs에 넣으면 여기에 나온다."])
	await free_play()


func calibration_terminal() -> void:
	await narrate(["싱크 보정 단말기. 박자에 맞춰 키를 누르면 오디오 지연을 재서 판정을 맞춰 준다."])
	await open_screen("res://scenes/calibration/calibration.tscn")


func varchive_terminal() -> void:
	await open_screen("res://scenes/varchive/varchive.tscn")


func dodge_terminal() -> void:
	await narrate(["별똥별 코인 대시 오락기! 방향키로 움직이고 Shift/Z로 대시하며 별똥별을 피해 코인을 모아 보자."])
	await open_screen("res://scenes/minigame/dodge_dash.tscn")


func town_fishing() -> void:
	await open_screen("res://scenes/minigame/fishing.tscn")


func talk_trainee() -> void:
	await say("trainee", ["어, 신입이세요? 저도 출근길에 손 좀 풀고 있었어요.", "저한테 이기면 광산으로 가는 길을 열어 드릴게요."])
	if await ask("trainee", "가볍게 한 판 붙어 볼래요?", ["좋아, 하자!", "조금 이따가"]) != 0:
		return
	if not flag("tutorial_heard"):
		set_flag("tutorial_heard")
		await say("lion", [
			"노트 치는 키는 %s야! 내려오는 노트가 판정선에 닿을 때 눌러." % GameState.key_text(GameState.active_4k_key_names()),
			"정확하게 칠수록 상대 체력이 쭉쭉 깎이고, 놓치면 네 체력이 닳아.",
			"곡 끝나기 전에 상대 체력을 0으로 만들면 승리야!",
		])
	if not await battle("b02"):
		return
	await say("trainee", ["와, 손 진짜 빠르시네요.", "약속대로 길을 열어 드릴게요. 반장님한테도 한번 도전해 보세요!"])
	Dialogue.toast("고철 광산으로 가는 길이 열렸다!")
	for a in field.actors_at(at("9")):
		remove(a)


func talk_elder() -> void:
	await say("elder", ["허허, 사돌 마을에 온 걸 환영하네.", "요즘엔 통 도전자가 안 보여서 걱정이었지."])
	if not flag("elder_gift"):
		set_flag("elder_gift")
		await say("elder", ["자네 눈빛이 마음에 드는군. 얼마 안 되지만 받아 두게."])
		give_points(100)
		await say("elder", ["룰렛 상점에서 옵션을 하나 뽑아 보게. 100 P면 한 번 돌릴 수 있지."])
	else:
		await say("elder", [World.objective()])


func talk_villager() -> void:
	await say("villager", [
		"룰렛 옵션 알아? 상점에서 뽑아서 메뉴(X)에서 두 개까지 낄 수 있어.",
		"미러, 랜덤 같은 위험 옵션은 어렵지만 이기면 포인트를 더 줘.",
		"포인트는 상자를 열거나 부탁을 들어주면 모을 수 있어.",
	])


func talk_metronome() -> void:
	await say("metronome", ["박자 감각 테스트 한 판 어때? 소리 없이 화면 BPM대로 17번만 눌러 봐.", "오차 2% 안이면 대성공, 5% 안이면 성공이야."])
	if await ask("metronome", "도전하겠나?", ["도전!", "다음에"]) != 0:
		return
	var r: Dictionary = await open_screen("res://scenes/minigame/metronome.tscn")
	if r.is_empty():
		return
	if r["error"] <= 0.02 and not flag("metro_perfect"):
		set_flag("metro_perfect")
		await say("metronome", ["대단하군! 머릿속에 메트로놈이 들어 있어. 이걸 가져가게."])
		await _give_reward({"option": "lenient"})
	elif r["error"] <= 0.05 and GameState.get_var("metro_wins") < 5:
		GameState.add_var("metro_wins", 1)
		await say("metronome", ["좋은 박자 감각이야."])
		give_points(30)
	else:
		await say("metronome", ["흠, 박자가 흔들렸군. 언제든 다시 오게."])


func talk_watcher() -> void:
	await say("watcher", ["너의 실력이 보여!", "6명의 플레이를 보고 진짜 고수 2명을 맞혀 봐. 판정 색을 잘 보라고."])
	if await ask("watcher", "해 볼래?", ["해 보자", "다음에"]) != 0:
		return
	var ok: bool = await open_screen("res://scenes/minigame/watch.tscn")
	if not ok:
		await say("watcher", ["아깝다! 고수는 GREAT보다 PERFECT가 훨씬 많아."])
	elif not flag("watch_first"):
		set_flag("watch_first")
		await say("watcher", ["눈이 좋은데? 상으로 이걸 줄게."])
		await _give_reward({"option": "combo"})
	elif GameState.get_var("watch_wins") < 5:
		GameState.add_var("watch_wins", 1)
		await say("watcher", ["역시 보는 눈이 있어."])
		give_points(30)
	else:
		await say("watcher", ["이제 내가 배워야겠는걸."])


func talk_lion() -> void:
	if GameState.won("b04") and not GameState.won("b05"):
		await lion_battle()
		return
	await say("lion", [World.objective()])
	if GameState.won("b12"):
		await say("lion", ["우리 진짜 해냈어! 사돌단 최고!"])


## 전투 5: 사돌이. 렉카 기사를 이긴 뒤
func lion_battle() -> void:
	await say("lion", [
		"잠깐, 나 빼고 판 깔면 섭하지! 오늘은 내가 무대 찢는다.",
		"블랙박스 속 REMILIA, 웃고 있었지? 널 기다리는 것 같더라.",
		"자, 스칼렛 성에 가기 전에 나부터 이겨 봐. 곡은 Showtime!",
	])
	if await ask("lion", "나랑 한 판!", ["좋아, 덤벼!", "준비하고 올게"]) != 0:
		await say("lion", ["언제든 기다릴게."])
		return
	if not await battle("b05"):
		return
	await say("lion", [
		"크, 손맛 제대로네! 몸 좀 풀렸지?",
		"게이트에 은빛 호수가 떴어. 어서 가자!",
	])
	Dialogue.toast("래더 게이트에 은빛 호수가 열렸다!")
	unmark("lion")


func talk_luna() -> void:
	if not flag("luna_met"):
		set_flag("luna_met")
		unmark("luna")
		await say("luna", [
			"어, 새로 온 도전자 맞지? 반가워! 난 은빛 여우 수인 루나야.",
			"귀가 예민해서 4키 박자 어긋나는 소리까지 다 들리거든. 이거, 첫 만남 선물이야!",
		])
		give_points(80)
	else:
		await say("luna", ["꼬리 털 다듬으면서 구경하고 있었어. 오늘 컨디션 어때?"])
	var pick := await ask("luna", "나랑 뭐 하고 놀래?", ["가볍게 한 판 붙기", "동네 소식 듣기", "다음에 할게"])
	if pick == 1:
		await play_dialogue("res://data/dialogues/luna_backstage.dialogue", "start")
		return
	if pick != 0:
		await say("luna", ["알겠어! 손 풀고 싶으면 언제든 말 걸어."])
		return
	var spar := {
		"enemy": "luna",
		"bg": "arena",
		"tier": "SPARRING",
		"color": "#ff6499",
		"chart_path": "res://songs/story/b02.osz",
		"attack": 6,
		"hp_ratio": 0.65,
	}
	var result := await Game.start_battle(spar)
	if result == "win":
		await say("luna", ["으악, 귀까지 쫑긋했는데 졌네! 손 진짜 빠르다, {player}."])
	else:
		await say("luna", ["후훗, 여우 귀는 못 속이지! 다음엔 꼭 이겨 봐."])
